// Consume the typed records from lower.s, before LLVM syntax is introduced.
use super::llvm::Failure;
use std::collections::VecDeque;
use std::fmt::Write;

fn operand(word: &str) -> Result<String, Failure> {
    if let Some(hex) = word.strip_prefix("0x") {
        let bits = u64::from_str_radix(hex, 16)
            .map_err(|_| Failure::Compiler("invalid numeric literal".into()))?;
        let x = f64::from_bits(bits) as f32;
        if !x.is_finite() {
            return Err(Failure::Unsupported(
                "literal outside finite f32 range".into(),
            ));
        }
        return Ok(format!("bitcast<f32>(0x{:08x}u)", x.to_bits()));
    }
    if matches!(word, "true" | "false") {
        return Ok(word.to_owned());
    }
    if let Some(id) = word.strip_prefix('%') {
        if (id.starts_with('v') || id.starts_with('a')) && id[1..].parse::<u32>().is_ok() {
            return Ok(id.to_owned());
        }
    }
    Err(Failure::Compiler(format!("bad operand {word}")))
}

pub(super) fn emit(mut rows: VecDeque<String>, captures: usize) -> Result<String, Failure> {
    if captures > 4 {
        return Err(Failure::Unsupported(
            "more than four numeric captures".into(),
        ));
    }
    let result = rows
        .pop_back()
        .ok_or_else(|| Failure::Compiler("missing result".into()))?;
    let mut code = String::from("fn s3_lane(v0: f32");
    let mut args = String::new();
    for i in 0..captures {
        write!(code, ", a{i}: f32").unwrap();
        write!(args, ", params[{i}]").unwrap();
    }
    code.push_str(") -> f32 {\n");
    for row in rows {
        let words: Vec<_> = row.split_whitespace().collect();
        let [op, dst, a, b, rest @ ..] = words.as_slice() else {
            return Err(Failure::Compiler(format!("incomplete record {row}")));
        };
        let (dst, a, b) = (operand(dst)?, operand(a)?, operand(b)?);
        let rhs = match (*op, rest) {
            ("pick" | "bit", [c]) => format!("select({}, {b}, {a})", operand(c)?),
            (op, []) => {
                let token = match op {
                    "add" => "+",
                    "sub" => "-",
                    "mul" => "*",
                    "div" => "/",
                    "rem" => "%",
                    "lt" => "<",
                    "gt" => ">",
                    "le" => "<=",
                    "ge" => ">=",
                    "eq" => "==",
                    "and" => "&&",
                    "xor" => "!=",
                    _ => return Err(Failure::Unsupported(format!("operation {op}"))),
                };
                format!("{a} {token} {b}")
            }
            _ => return Err(Failure::Compiler(format!("bad record {row}"))),
        };
        writeln!(code, "  let {dst} = {rhs};").unwrap();
    }
    writeln!(code, "  return {};\n}}", operand(&result)?).unwrap();
    code.push_str("@group(0) @binding(0) var<storage, read_write> items: array<f32>;\n");
    if captures != 0 {
        code.push_str("@group(0) @binding(1) var<uniform> params: vec4<f32>;\n");
    }
    code.push_str("@compute @workgroup_size(256)\nfn s3_map(@builtin(global_invocation_id) id: vec3<u32>) {\n  if (id.x >= arrayLength(&items)) { return; }\n");
    writeln!(code, "  items[id.x] = s3_lane(items[id.x]{args});\n}}").unwrap();
    Ok(code)
}
