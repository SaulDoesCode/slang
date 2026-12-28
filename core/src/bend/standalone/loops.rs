//! Run the Slang scanner and loop operand reader on inert UTF-8 bytes.
//! The host supplies the shared vocabulary and transports the typed rows.
use super::{link, llvm, VecDeque};
use crate::rt::{CMD_WORDS, RESERVED};

fn read_operands(src: &str) -> Result<VecDeque<String>, String> {
    use std::fmt::Write;
    let mut bytes = String::new();
    for b in src.bytes() {
        write!(bytes, "{b} ").unwrap();
    }
    let vocabulary = |words: &[&str], value: &str| {
        let mut pairs = String::new();
        for word in words {
            write!(pairs, "{} {value} ", crate::data::hex(word.as_bytes())).unwrap();
        }
        pairs
    };
    let reader = llvm::Stage {
        name: "operands",
        source: concat!(include_str!("../scan.s"), "\n", include_str!("../operands.s")),
    };
    let input = VecDeque::from([
        // The scanner's first (empty) scope installs its definitions.
        // The reader collects spans for the real scopes in lists.
        String::new(),
        crate::data::hex(src.as_bytes()),
        bytes,
        vocabulary(CMD_WORDS, "1"),
        vocabulary(&RESERVED, "-1"),
        RESERVED.len().to_string(),
    ]);
    let output = llvm::run_stage(None, reader, input).map_err(|e| match e {
        llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
    })?;
    output.lines().map(str::trim).filter(|line| !line.is_empty()).map(|line| {
        if line.split_whitespace().count() != 2 {
            return Err("invalid Slang operand record".into());
        }
        Ok(line.to_owned())
    }).collect()
}

pub fn build_loops(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    if stages.is_some() {
        return Err("loop compilation uses the in-process Slang assembler".into());
    }
    let mut rows = read_operands(src)?;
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
            "' 42 > ' emit$ emit. 'λ ~name~' >",
            "{ nested { notes } } // { {λ} > } title$ title. -2147483648 low# low~ >",
            "x <_ {~x~} row /l row size #l row -1 last [l] last~ >",
            "{ i~ 2 == <-? // i; step.. } step$ 0 i# step.",
        ] {
            let mut seed = Tokens { names: Interner::new(), rows: VecDeque::new() };
            seed.body(source, true).unwrap();
            let actual = read_operands(source).unwrap();
            for (i, (got, expected)) in actual.iter().zip(&seed.rows).enumerate() {
                assert_eq!(got, expected, "operand {i}");
            }
            assert_eq!(actual.len(), seed.rows.len());
        }
    }
}
