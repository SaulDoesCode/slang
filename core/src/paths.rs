use crate::json::J;
use std::{fs, path::Path};
type R<T> = Result<T, String>;
fn clean(s: &str) -> String {
    let mut stack = vec![];
    for part in s.split('/') {
        match part {
            "" | "." => (),
            ".." if stack.last().is_some_and(|v| *v != "..") => {
                stack.pop();
            }
            ".." if s.starts_with('/') => (),
            _ => stack.push(part),
        }
    }
    if s.starts_with('/') {
        format!("/{}", stack.join("/"))
    } else if stack.is_empty() {
        ".".into()
    } else {
        stack.join("/")
    }
}
fn relative(base: &str, target: &str) -> R<String> {
    if base.starts_with('/') != target.starts_with('/') {
        return Err("different path roots".into());
    }
    fn parts(s: &str) -> Vec<&str> {
        s.split('/').filter(|v| !matches!(*v, "" | ".")).collect()
    }
    let (a, b) = (parts(base), parts(target));
    let n = a.iter().zip(&b).take_while(|(x, y)| x == y).count();
    if a[n..].contains(&"..") {
        return Err("unknown parent path".into());
    }
    let mut result = vec![".."; a.len() - n];
    result.extend_from_slice(&b[n..]);
    Ok(clean(&result.join("/")))
}

// Match one component at a time. A complete ** component can consume zero
// or more components. Both tables retain only the previous row.
fn component(pattern: &str, value: &str) -> bool {
    if !pattern.contains(['*', '?']) {
        return pattern == value;
    }
    let mut row = vec![false; value.chars().count() + 1];
    row[0] = true;
    for p in pattern.chars() {
        let mut prev = row[0];
        row[0] &= p == '*';
        for (i, c) in value.chars().enumerate() {
            let hit = if p == '*' {
                row[i] || row[i + 1]
            } else {
                prev && (p == '?' || p == c)
            };
            prev = row[i + 1];
            row[i + 1] = hit;
        }
    }
    *row.last().unwrap()
}
fn matches(pattern: &str, path: &str, budget: &mut usize) -> R<bool> {
    *budget = budget
        .checked_sub((pattern.len() + 1).saturating_mul(path.len() + 1))
        .ok_or("glob work limit")?;
    if pattern.starts_with('/') != path.starts_with('/') {
        return Ok(false);
    }
    let parts: Vec<_> = path.split('/').collect();
    let mut row = vec![false; parts.len() + 1];
    row[0] = true;
    for p in pattern.split('/') {
        if p == "**" {
            for i in 1..row.len() {
                row[i] |= row[i - 1]
            }
        } else {
            for i in (1..row.len()).rev() {
                row[i] = row[i - 1] && component(p, parts[i - 1])
            }
            row[0] = false;
        }
    }
    Ok(row[parts.len()])
}
fn walk(root: &Path, glob: &str, budget: &mut usize) -> R<String> {
    if !fs::symlink_metadata(root)
        .map_err(|e| e.to_string())?
        .is_dir()
    {
        return Err("expected a directory".into());
    }
    let mut pending = vec![String::new()];
    let mut files = vec![];
    let mut count = 0;
    let mut bytes = 0;
    while let Some(dir) = pending.pop() {
        for item in fs::read_dir(root.join(&dir)).map_err(|e| e.to_string())? {
            let item = item.map_err(|e| e.to_string())?;
            let kind = item.file_type().map_err(|e| e.to_string())?;
            let name = item
                .file_name()
                .into_string()
                .map_err(|_| "non-UTF-8 filename")?;
            let path = if dir.is_empty() {
                name
            } else {
                format!("{dir}/{name}")
            };
            count += 1;
            bytes += path.len();
            if count > 100_000 || bytes > crate::data::BYTE_LIMIT {
                return Err("directory walk limit".into());
            }
            if kind.is_dir() {
                pending.push(path)
            } else if kind.is_file() && matches(glob, &path, budget)? {
                files.push(path)
            }
        }
    }
    files.sort_unstable();
    Ok(J::Arr(files.into_iter().map(J::Str).collect()).dump())
}
pub fn call(word: &str, a: &[&str]) -> R<String> {
    if a.iter().any(|s| s.len() > 4096 || s.contains('\0')) {
        return Err("invalid path or pattern".into());
    }
    let mut budget = 64_000_000;
    let s = clean(a[0]);
    let p = Path::new(&s);
    match word {
        "path_clean" => Ok(s),
        "path_join" => Ok(if a[1].starts_with('/') {
            clean(a[1])
        } else {
            clean(&format!("{s}/{}", a[1]))
        }),
        "path_relative" => relative(&s, &clean(a[1])),
        "path_parent" => Ok(clean(&format!("{s}/.."))),
        "path_base" => Ok(s.rsplit('/').next().unwrap_or("").into()),
        "path_ext" => Ok(p.extension().and_then(|x| x.to_str()).unwrap_or("").into()),
        "path_stem" => Ok(p.file_stem().and_then(|x| x.to_str()).unwrap_or("").into()),
        "path_match" => Ok((matches(a[1], a[0], &mut budget)? as u8).to_string()),
        "fs_walk" => walk(Path::new(a[0]), a[1], &mut budget),
        _ => Err("unknown path operation".into()),
    }
}
