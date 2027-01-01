//! One Slang program reads source, emits code and links the executable.
//! Only source, shared vocabulary and the finished image cross the host boundary.
use super::{llvm, VecDeque};
use crate::rt::{CMD_WORDS, RESERVED};

macro_rules! operand_stage {
    ($prelude:literal) => {
        concat!(
            include_str!($prelude),
            include_str!("../spans.s"),
            include_str!("../operands.s"),
            include_str!("../operand-output.s"),
        )
    };
}

pub const OPERANDS: llvm::Stage = llvm::Stage {
    name: "operands",
    source: operand_stage!("../../../../tools/core-prelude.s"),
};

macro_rules! numeric_stage {
    ($driver:literal) => {
        concat!(
            include_str!("../spans.s"),
            include_str!("../operands.s"),
            include_str!("../word-bytes.s"),
            include_str!("../loop-link.s"),
            include_str!("../loop-runtime.s"),
            include_str!("../loop-emit.s"),
            include_str!($driver),
        )
    };
}

// Package the same Slang scope reader in the seed and diagnostic driver.
macro_rules! compiler {
    ($driver:literal) => {
        concat!(
            numeric_stage!("../module-spans.s"),
            include_str!("../utf8.s"),
            include_str!("../bindings.s"),
            include_str!("../module-files.s"),
            include_str!("../scopes.s"),
            include_str!("../imports.s"),
            include_str!("../core-words.s"),
            include_str!("../walk-order.s"),
            include_str!("../walk-tables.s"),
            include_str!("../choices.s"),
            include_str!("../program.s"),
            include_str!($driver),
        )
    };
}

// The shared module reader uses core even in the unpackaged diagnostic.
pub const EMITTER: llvm::Stage = llvm::Stage {
    name: "loops",
    source: concat!(
        include_str!("../../../../tools/core-prelude.s"),
        compiler!("../loops.s"),
        "diagnose.\n",
    ),
};

const PRELUDE: &str = include_str!("../../../../tools/core-prelude.s");

// The interpreter must use the bundled library even when invoked from a
// directory with its own std/core.s. Installed stages use the normal import.
fn diagnostic(prelude: &str) -> String {
    let mut source = prelude.to_owned();
    source.push_str(compiler!("../loops.s"));
    pack_libraries(&mut source);
    source.push_str("diagnose.\n");
    source
}

pub fn emitter_source() -> String {
    diagnostic(PRELUDE)
}

fn emitter(external: bool) -> llvm::Stage {
    static SOURCE: std::sync::OnceLock<String> = std::sync::OnceLock::new();
    if external {
        return EMITTER;
    }
    let source = SOURCE.get_or_init(|| diagnostic(include_str!("../../../std/core.s")));
    llvm::Stage { source, ..EMITTER }
}

// The last three commands belong only to the freestanding loop profile.
fn words() -> impl Iterator<Item = &'static str> {
    CMD_WORDS.iter().copied().chain(["byte_stdin", "byte_stdout", "byte_load"])
}

fn vocabulary() -> Vec<i32> {
    let mut cells = Vec::new();
    let mut append = |word: &str, code| {
        cells.extend([code, word.len() as i32]);
        cells.extend(word.bytes().map(i32::from));
    };
    for word in RESERVED {
        append(word, -1);
    }
    for (index, word) in words().enumerate() {
        append(word, -2 - index as i32);
    }
    cells
}

// Order matches mapCommands. Look up positions at installation time.
fn commands() -> String {
    [
        "//", "<_", ">", "<--", "+", "-", "*", "%", "<<", "<<=",
        ">>", ">>=", "==", "l", "[l]", "l=", "/l", "#l", "=", "l-",
        "byte_stdin", "byte_stdout", "byte_load",
    ].map(|word| words().position(|w| w == word).unwrap().to_string()).join(" ")
}

pub fn compiler_source() -> String {
    use std::fmt::Write;
    let mut source = PRELUDE.to_owned();
    source.push_str(compiler!("../slangc.s"));
    writeln!(source, "{} firstSlot#", RESERVED.len()).unwrap();
    writeln!(source, "{} commands l", commands()).unwrap();
    for row in vocabulary().chunks(32) {
        for cell in row {
            write!(source, "{cell} ").unwrap();
        }
        source.push_str("chars l\n");
    }
pack_libraries(&mut source);
    source.push_str("assemble.\n");
    source
}

// Same library rows as tools/package.s, in tools/compiler.sources order.
fn pack_libraries(source: &mut String) {
    use std::fmt::Write;
    for (bytes, list) in [
        (&include_bytes!("../../../std/core.s")[..], "fileBytes"),
        (&include_bytes!("../../../std/line.s")[..], "extras"),
    ] {
        for row in bytes.chunks(32) {
            for byte in row {
                write!(source, "{byte} ").unwrap();
            }
            writeln!(source, "{list} l").unwrap();
        }
    }
}

fn source_input(src: &str) -> Result<VecDeque<String>, String> {
    use std::fmt::Write;
    let table = vocabulary();
    if src.len() + table.len() > 524288 {
        return Err("loop source and vocabulary exceed 524288 byte cells".into());
    }
    let mut bytes = String::new();
    for cell in src.bytes().map(i32::from).chain(table) {
        write!(bytes, "{cell} ").unwrap();
    }
    Ok(VecDeque::from([src.len().to_string(), RESERVED.len().to_string(), bytes]))
}

pub fn build_loops(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    let mut input = source_input(src)?;
    input.push_front(commands());
    let output = llvm::run_stage(stages, emitter(stages.is_some()), input).map_err(|e| match e {
        llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
    })?;
    let image = output.split_ascii_whitespace().map(|b| b.parse::<u8>())
        .collect::<Result<Vec<_>, _>>().map_err(|_| "invalid Slang emitter output")?;
    super::checked_image(image)
}

#[cfg(test)]
mod tests {
    use super::*;
    // The old adapter remains an independent test oracle only.
    use crate::rt::{parse_plain, Cmd as Instruction, Interner, Op, Part, Sym, RESERVED, S_EQ};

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

    fn read_operands(src: &str, stages: Option<&std::path::Path>) -> Result<VecDeque<String>, String> {
        // Match the seed emitter's isolated interpreter. It has no filesystem library.
        let embedded = llvm::Stage {
            source: operand_stage!("../../../std/core.s"),
            ..OPERANDS
        };
        let output = llvm::run_stage(stages, embedded, source_input(src)?).map_err(|e| match e {
            llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
        })?;
        decode_rows(src, &output)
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
    fn scoped_emitter_requires_the_scope_reader() {
        let source = include_str!("../loop-emit.s");
        assert!(read_operands(source, None).is_err());
        if let Some(dir) = std::env::var_os("LOOP_STAGES") {
            let stages = Some(std::path::Path::new(&dir));
            assert!(read_operands(source, stages).is_err());
            build_loops(EMITTER.source, stages).unwrap();
        }
    }

    #[test]
    fn slang_operands_match_seed() {
        for source in [
            include_str!("../../../../examples/standalone-refine.s"),
            // The protocol describes the input program. Its reader's
            // own import sits outside the plain definitions being tested.
            OPERANDS.source.strip_prefix(PRELUDE).unwrap(),
            // The emitter now contains private slots. Exercise the
            // plain protocol on the shared files without those slots.
            concat!(
                include_str!("../spans.s"),
                include_str!("../operands.s"),
                include_str!("../word-bytes.s"),
                include_str!("../loop-link.s"),
                include_str!("../loop-runtime.s"),
                include_str!("../module-spans.s"),
            ),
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
