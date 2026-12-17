// Consume the typed records from lower.s, before LLVM syntax is introduced.
use super::llvm::Failure;
use std::collections::VecDeque;
use std::fmt::Write;

#[derive(Clone, Copy, PartialEq)]
enum Target {
    Wgsl,
    Pixel,
    Number,
}

fn operand(word: &str, target: Target) -> Result<String, Failure> {
    if let Some(hex) = word.strip_prefix("0x") {
        let bits = u64::from_str_radix(hex, 16)
            .map_err(|_| Failure::Compiler("invalid numeric literal".into()))?;
        let number = f64::from_bits(bits);
        if target == Target::Number {
            if !number.is_finite() {
                return Err(Failure::Unsupported("non-finite literal".into()));
            }
            return Ok(format!("({number:?})"));
        }
        let x = number as f32;
        if !x.is_finite() {
            return Err(Failure::Unsupported(
                "literal outside finite f32 range".into(),
            ));
        }
        if target == Target::Pixel {
            return Ok(format!("({:?})", f64::from(x)));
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

// All targets consume the same validated scalar records. The JS version runs
// in a tight pixel loop, with no source parsing or interpreter calls per pixel.
fn body(
    code: &mut String,
    rows: &VecDeque<String>,
    result: &str,
    target: Target,
) -> Result<String, Failure> {
    let operand = |word| operand(word, target);
    for row in rows {
        let words: Vec<_> = row.split_whitespace().collect();
        let [op, dst, a, b, rest @ ..] = words.as_slice() else {
            return Err(Failure::Compiler(format!("incomplete record {row}")));
        };
        let (dst, a, b) = (operand(dst)?, operand(a)?, operand(b)?);
        let rhs = match (*op, rest) {
            ("pick" | "bit", [c]) if target != Target::Wgsl => format!("{a} ? {b} : {}", operand(c)?),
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
                if target == Target::Pixel && matches!(op, "add" | "sub" | "mul" | "div" | "rem") {
                    format!("Math.fround({a} {token} {b})")
                } else {
                    format!("{a} {token} {b}")
                }
            }
            _ => return Err(Failure::Compiler(format!("bad record {row}"))),
        };
        writeln!(code, "  let {dst} = {rhs};").unwrap();
    }
    Ok(operand(result)?)
}

pub(super) fn emit(
    mut rows: VecDeque<String>,
    captures: usize,
    cpu: Option<&mut String>,
) -> Result<String, Failure> {
    let fragment = cpu.is_some();
    let uniforms = captures.saturating_sub(usize::from(fragment));
    if uniforms > 4 {
        return Err(Failure::Unsupported(
            "more than four numeric uniforms".into(),
        ));
    }
    let result = rows
        .pop_back()
        .ok_or_else(|| Failure::Compiler("missing result".into()))?;
    let mut code = String::from("fn s3_lane(v0: f32");
    let mut args = String::new();
    for i in 0..captures {
        write!(code, ", a{i}: f32").unwrap();
        if fragment && i == 0 {
            args.push_str(", floor(pos.y)");
        } else {
            write!(args, ", params[{}]", i - usize::from(fragment)).unwrap();
        }
    }
    code.push_str(") -> f32 {\n");
    let value = body(&mut code, &rows, &result, Target::Wgsl)?;
    writeln!(code, "  return {value};\n}}").unwrap();
    if let Some(cpu) = cpu {
        cpu.push_str("export function s3Pixel(v0, a0, params) {\n");
        for i in 0..uniforms {
            writeln!(cpu, "  const a{} = Math.fround(params[{i}]);", i + 1).unwrap();
        }
        let value = body(cpu, &rows, &result, Target::Pixel)?;
        writeln!(
            cpu,
            "  return Math.min(16777215, Math.max(0, {value})) >>> 0;\n}}"
        )
        .unwrap();
        if uniforms > 0 {
            code.push_str("@group(0) @binding(0) var<uniform> params: vec4<f32>;\n");
        }
        code.push_str(
            r#"
@vertex fn s3_vertex(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
  let p = vec2<f32>(f32((i << 1u) & 2u), f32(i & 2u));
  return vec4<f32>(p * 2.0 - 1.0, 0.0, 1.0);
}

@fragment fn s3_fragment(@builtin(position) pos: vec4<f32>) -> @location(0) vec4<f32> {
"#,
        );
        writeln!(
            code,
            "  let rgb = u32(clamp(s3_lane(floor(pos.x){args}), 0.0, 16777215.0));"
        )
        .unwrap();
        code.push_str("  let bytes = vec3<u32>(rgb >> 16u, rgb >> 8u, rgb) & vec3<u32>(255u);\n  return vec4<f32>(vec3<f32>(bytes) / 255.0, 1.0);\n}\n");
        return Ok(code);
    }
    code.push_str("@group(0) @binding(0) var<storage, read_write> items: array<f32>;\n");
    if captures != 0 {
        code.push_str("@group(0) @binding(1) var<uniform> params: vec4<f32>;\n");
    }
    code.push_str("@compute @workgroup_size(256)\nfn s3_map(@builtin(global_invocation_id) id: vec3<u32>) {\n  if (id.x >= arrayLength(&items)) { return; }\n");
    writeln!(code, "  items[id.x] = s3_lane(items[id.x]{args});\n}}").unwrap();
    Ok(code)
}

pub(super) fn lane_js(mut rows: VecDeque<String>, captures: usize) -> Result<String, Failure> {
    let result = rows
        .pop_back()
        .ok_or_else(|| Failure::Compiler("missing result".into()))?;
    let mut code = String::from("export function s3Lane(v0");
    for i in 0..captures {
        write!(code, ", a{i}").unwrap();
    }
    code.push_str(") {\n");
    let value = body(&mut code, &rows, &result, Target::Number)?;
    writeln!(code, "  return {value};\n}}").unwrap();
    Ok(code)
}
