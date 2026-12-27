//! Feed the existing scanner's typed tokens to the Slang loop assembler.
//! Only integer operands and interned IDs cross the boundary. In particular,
//! input text cannot inject labels, instructions or executable source.
use super::{link, llvm, VecDeque};
use crate::rt::{parse_plain, Cmd as Instruction, Interner, Op, Sym, RESERVED, S_EQ};
use std::collections::HashSet;

struct Tokens {
    names: Interner,
    scripts: HashSet<Sym>,
    rows: VecDeque<String>,
}

impl Tokens {
    fn slot(&self, s: Sym) -> Result<u32, String> {
        if (s.0 as usize) < RESERVED.len() || self.names.is_local(s) || s.0 >= 16384 {
            return Err(format!("unsupported loop slot {}", self.names.name(s)));
        }
        Ok(s.0)
    }

    fn body(&mut self, src: &str, script: Option<Sym>) -> Result<(), String> {
        use Op::*;
        let code = parse_plain(src, &mut self.names)?;
        let mut ops = code.ops.as_slice();
        let mut definitions = script.is_none();
        while !ops.is_empty() {
            match ops {
                [Push(_), Cmd(Instruction::Comment), rest @ ..] => {
                    ops = rest;
                    continue;
                }
                [Push(body), Def(id), rest @ ..] if definitions => {
                    let label = self.slot(*id)?;
                    if self.scripts.contains(id) {
                        return Err("duplicate loop script".into());
                    }
                    self.rows.push_back(format!("begin {label}"));
                    self.body(&body.text(), Some(*id))?;
                    self.rows.push_back("end 0".into());
                    self.scripts.insert(*id);
                    ops = rest;
                    continue;
                }
                _ => {}
            }
            definitions = false;
            let row = match &ops[0] {
                Word(_, _, Some(n)) if *n == *n as i32 as f64 => {
                    format!("literal {}", *n as i32 as u32)
                }
                Word(_, s, None) => format!("name {}", self.slot(*s)?),
                Lookup(S_EQ) => "result 0".into(),
                Lookup(s) => format!("load {}", self.slot(*s)?),
                SetNum(s) => format!("store {}", self.slot(*s)?),
                Inc(s) => format!("inc {}", self.slot(*s)?),
                Call(s) if self.scripts.contains(s) => format!("call {}", s.0),
                CallPass(s) if Some(*s) == script && ops.len() == 1 => format!("tail {}", s.0),
                Cond(sense, action) => {
                    let label = match &**action {
                        Call(s) if self.scripts.contains(s) => s.0,
                        Cmd(Instruction::Ret) if script.is_some() => 0,
                        _ => return Err("unsupported conditional loop action".into()),
                    };
                    format!("{} {label}", if *sense { "yes" } else { "no" })
                }
                Cmd(c)
                    if matches!(
                        c,
                        Instruction::Comment
                            | Instruction::ReadIn
                            | Instruction::Print
                            | Instruction::Exit
                            | Instruction::Add
                            | Instruction::Sub
                            | Instruction::Mul
                            | Instruction::Mod
                            | Instruction::Lt
                            | Instruction::Le
                            | Instruction::Gt
                            | Instruction::Ge
                            | Instruction::NumEq
                            | Instruction::LPush
                            | Instruction::LGet
                            | Instruction::LSet
                            | Instruction::LDel
                    ) =>
                {
                    format!("{} 0", c.word())
                }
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
        scripts: HashSet::new(),
        rows: VecDeque::new(),
    };
    tokens.body(src, None)?;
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
