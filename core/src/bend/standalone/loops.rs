//! Run the Slang scanner and loop operand reader on inert UTF-8 bytes.
//! The host supplies the shared vocabulary and transports the typed rows.
use super::{link, llvm, VecDeque};
use crate::rt::{CMD_WORDS, RESERVED};

pub const OPERANDS: llvm::Stage = llvm::Stage {
    name: "operands",
    source: concat!(include_str!("../spans.s"), "\n", include_str!("../operands.s")),
};

pub const EMITTER: llvm::Stage = llvm::Stage {
    name: "emitter",
    source: concat!(
        include_str!("../loop-link.s"),
        include_str!("../loop-runtime.s"),
        include_str!("../loop-emit.s"),
    ),
};

fn read_pairs(src: &str, stages: Option<&std::path::Path>) -> Result<(String, String), String> {
    use std::fmt::Write;
    let mut bytes = String::new();
    for b in src.bytes() {
        write!(bytes, "{b} ").unwrap();
    }
    let source = if stages.is_some() { bytes.clone() } else { String::new() };
    // Supply vocabulary as data. Slang compares names against the same
    // byte tape, including when compiling its own reader.
    let mut cells = src.len();
    let mut append = |word: &str, code: i32| {
        write!(bytes, "{code} {} ", word.len()).unwrap();
        for b in word.bytes() {
            write!(bytes, "{b} ").unwrap();
        }
        cells += 2 + word.len();
    };
    for word in RESERVED {
        append(word, -1);
    }
    for (index, word) in CMD_WORDS.iter().enumerate() {
        append(word, -2 - index as i32);
    }
    if cells > 524288 {
        return Err("loop source and vocabulary exceed 524288 byte cells".into());
    }
    let input = VecDeque::from([src.len().to_string(), RESERVED.len().to_string(), bytes]);
    let output = llvm::run_stage(stages, OPERANDS, input).map_err(|e| match e {
        llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
    })?;
    Ok((source, output))
}

// Carry numeric pairs directly to Slang. The emitter resolves all source
// spans, symbols, instruction encodings, relocations and ELF fields.
fn emit(dir: &std::path::Path, source: String, pairs: &str) -> Result<Vec<u8>, String> {
    let commands = [
        "//", "<_", ">", "<--", "+", "-", "*", "%", "<<", "<<=",
        ">>", ">>=", "==", "l", "[l]", "l=", "/l", "#l", "=", "l-",
    ].map(|word| CMD_WORDS.iter().position(|&w| w == word).unwrap().to_string()).join(" ");
    let tape = pairs.split_ascii_whitespace().collect::<Vec<_>>().join(" ");
    let input = VecDeque::from([commands, source, tape]);
    let output = llvm::run_stage(Some(dir), EMITTER, input).map_err(|e| match e {
        llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
    })?;
    let image = output.split_ascii_whitespace().map(|b| b.parse::<u8>())
        .collect::<Result<Vec<_>, _>>().map_err(|_| "invalid Slang emitter output")?;
    super::checked_image(image)
}

fn decode_rows(src: &str, output: &str) -> Result<VecDeque<String>, String> {
    const TAGS: [&str; 15] = [
        "", "name", "literal", "command", "result", "load", "store", "inc",
        "call", "tail", "yes", "no", "begin", "end", "interpolate",
    ];
    const BAD: &str = "invalid Slang operand record";
    let mut rows = VecDeque::new();
    for row in output.lines().filter(|s| !s.trim().is_empty()) {
        let mut fields = row.split_whitespace();
        let tag = fields.next().and_then(|s| s.parse::<usize>().ok()).ok_or(BAD)?;
        let value = fields.next().and_then(|s| s.parse::<i32>().ok()).ok_or(BAD)?;
        if fields.next().is_some() {
            return Err(BAD.into());
        }
        rows.push_back(match tag {
            17..=144 => {
                let start = usize::try_from(value).map_err(|_| BAD)?;
                let text = src.get(start..start + (tag - 16)).ok_or(BAD)?;
                format!("text {}", crate::data::hex(text.as_bytes()))
            }
            2 => format!("literal {}", value as u32),
            3 => format!("command {}", CMD_WORDS.get(value as usize).ok_or(BAD)?),
            4 | 10 | 11 | 13 if value == 0 => format!("{} 0", TAGS[tag]),
            1 | 5..=12 | 14 if (RESERVED.len()..16384).contains(&(value as usize)) =>
                format!("{} {value}", TAGS[tag]),
            _ => return Err(BAD.into()),
        });
    }
    Ok(rows)
}


pub fn build_loops(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    let (source, pairs) = read_pairs(src, stages)?;
    if let Some(dir) = stages {
        return emit(dir, source, &pairs);
    }
    let mut rows = decode_rows(src, &pairs)?;
    rows.push_front(rows.len().to_string());
    rows.push_back("0".into());
    let stage = llvm::Stage {
        name: "loops",
        source: concat!(
            include_str!("../walk-start.s"),
            "\n",
            include_str!("../loops.s"),
            "\n",
            include_str!("../signed.s"),
            "\n",
            include_str!("../walk-finish.s"),
            "\n",
            include_str!("../elf.s")
        ),
    };
    link(None, stage, rows)
}

#[cfg(test)]
mod tests {
    use super::*;
    // The old adapter remains an independent test oracle only.
    use crate::rt::{parse_plain, Cmd as Instruction, Interner, Op, Part, Sym, RESERVED, S_EQ};

    fn read_operands(src: &str, stages: Option<&std::path::Path>) -> Result<VecDeque<String>, String> {
        decode_rows(src, &read_pairs(src, stages)?.1)
    }

    struct Tokens {
        names: Interner,
        rows: VecDeque<String>,
    }

    impl Tokens {
        fn slot(&self, s: Sym) -> Result<u32, String> {
            if (s.0 as usize) < RESERVED.len() || self.names.is_local(s) || s.0 >= 16384 {
                return Err(format!("unsupported loop slot {}", self.names.name(s)));
            }
            Ok(s.0)
        }

        fn body(&mut self, src: &str, mut definitions: bool) -> Result<(), String> {
            use Op::*;
            let code = parse_plain(src, &mut self.names)?;
            let mut ops = code.ops.as_slice();
            while !ops.is_empty() {
                match ops {
                    [Push(_), Cmd(Instruction::Comment), rest @ ..] => {
                        ops = rest;
                        continue;
                    }
                    [Push(body), Def(id), rest @ ..] if definitions => {
                        let label = self.slot(*id)?;
                        self.rows.push_back(format!("begin {label}"));
                        self.body(&body.text(), false)?;
                        self.rows.push_back("end 0".into());
                        ops = rest;
                        continue;
                    }
                    _ => {}
                }
                definitions = false;
                let row = match &ops[0] {
                    Push(v) if (1..=128).contains(&v.text().len()) =>
                        format!("text {}", crate::data::hex(v.text().as_bytes())),
                    Word(_, _, Some(n)) if *n == *n as i32 as f64 => {
                        format!("literal {}", *n as i32 as u32)
                    }
                    Word(_, s, None) => format!("name {}", self.slot(*s)?),
                    Lookup(S_EQ) => "result 0".into(),
                    Lookup(s) => format!("load {}", self.slot(*s)?),
                    SetNum(s) => format!("store {}", self.slot(*s)?),
                    Inc(s) => format!("inc {}", self.slot(*s)?),
                    Interp(parts) => match parts.as_slice() {
                        [Part::V(id)] => format!("interpolate {}", self.slot(*id)?),
                        _ => return Err("unsupported loop interpolation".into()),
                    },
                    Call(s) => format!("call {}", self.slot(*s)?),
                    CallPass(s) => format!("tail {}", self.slot(*s)?),
                    Cond(sense, action) => {
                        let label = match &**action {
                            Call(s) => self.slot(*s)?,
                            Cmd(Instruction::Ret) => 0,
                            _ => return Err("unsupported conditional loop action".into()),
                        };
                        format!("{} {label}", if *sense { "yes" } else { "no" })
                    }
                    Cmd(c) => format!("command {}", c.word()),
                    _ => {
                        return Err(format!(
                            "unsupported loop instruction at {}",
                            code.spans[code.ops.len() - ops.len()]
                        ))
                    }
                };
                self.rows.push_back(row);
                ops = &ops[1..];
            }
            Ok(())
        }
    }

    #[test]
    fn slang_operands_match_seed() {
        for source in [
            include_str!("../../../../examples/standalone-refine.s"),
            OPERANDS.source,
            "1 abc# 2 adc# abc~ adc~ > 0 abc# abc~ >",
            "1 l# l~ > 2 row l row 0 first [l] first~ >",
            "' 42 > ' emit$ emit. 'λ ~name~' >",
            "{ nested { notes } } // { {λ} > } title$ title. -2147483648 low# low~ >",
            "x <_ {~x~} row /l row size #l row -1 last [l] last~ >",
            "{ i~ 2 == <-? // i; step.. } step$ 0 i# step.",
        ] {
            let mut seed = Tokens { names: Interner::new(), rows: VecDeque::new() };
            seed.body(source, true).unwrap();
            let actual = read_operands(source, None).unwrap();
            if let Some(dir) = std::env::var_os("LOOP_STAGES") {
                let compiled = read_operands(source, Some(std::path::Path::new(&dir))).unwrap();
                assert_eq!(compiled, actual);
            }
            for (i, (got, expected)) in actual.iter().zip(&seed.rows).enumerate() {
                assert_eq!(got, expected, "operand {i}");
            }
            assert_eq!(actual.len(), seed.rows.len());
        }
    }
}
