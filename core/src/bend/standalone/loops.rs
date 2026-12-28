//! Feed the existing scanner's typed tokens to the Slang loop assembler.
//! Send fixed opcode spellings, integers, interned IDs and hex literals.
//! Input text cannot inject labels, instructions or executable source.
use super::{link, llvm, VecDeque};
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

pub fn build_loops(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    if stages.is_some() {
        return Err("loop compilation uses the in-process Slang assembler".into());
    }
    let mut tokens = Tokens {
        names: Interner::new(),
        rows: VecDeque::new(),
    };
    tokens.body(src, true)?;
    tokens.rows.push_front(tokens.rows.len().to_string());
    tokens.rows.push_back("0".into());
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
    link(None, stage, tokens.rows)
}
