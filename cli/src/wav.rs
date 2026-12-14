// Offline 48 kHz mono score. Store each clip once, then mix only overlapping spans.
use std::collections::HashMap;
use std::io::{self, Write};

struct Score {
    frames: usize,
    clips: Vec<Vec<i16>>,
    events: Vec<(usize, usize)>,
}

fn parse(text: &str) -> Result<Score, String> {
    let mut names = HashMap::new();
    let mut clips = Vec::new();
    let mut events = Vec::new();
    let mut frames = None;
    for (i, line) in text.lines().enumerate() {
        let err = || format!("invalid score at line {}", i + 1);
        let mut fields = line.split_whitespace();
        match fields.next() {
            None => continue,
            Some("length") if frames.is_none() => {
                let n: u32 = fields.next().ok_or_else(err)?.parse().map_err(|_| err())?;
                if n > (u32::MAX - 36) / 2 || fields.next().is_some() {
                    return Err(err());
                }
                frames = Some(n as usize);
            }
            Some("clip") => {
                let name = fields.next().ok_or_else(err)?;
                let pcm = fields
                    .map(str::parse)
                    .collect::<Result<Vec<i16>, _>>()
                    .map_err(|_| err())?;
                if pcm.is_empty() || names.insert(name, clips.len()).is_some() {
                    return Err(err());
                }
                clips.push(pcm);
            }
            Some("at") => {
                let start: usize = fields.next().ok_or_else(err)?.parse().map_err(|_| err())?;
                let id = *names.get(fields.next().ok_or_else(err)?).ok_or_else(err)?;
                if fields.next().is_some()
                    || start >= frames.ok_or_else(err)?
                    || events.last().is_some_and(|&(last, _)| last > start)
                {
                    return Err(err());
                }
                events.push((start, id));
            }
            _ => return Err(err()),
        }
    }
    Ok(Score {
        frames: frames.ok_or("missing length")?,
        clips,
        events,
    })
}

fn render(score: &Score, block: usize, mut out: impl Write) -> io::Result<()> {
    let bytes = score.frames as u32 * 2;
    out.write_all(b"RIFF")?;
    out.write_all(&(36 + bytes).to_le_bytes())?;
    out.write_all(b"WAVEfmt ")?;
    for word in [16u32, 0x00010001, 48000, 96000, 0x00100002] {
        out.write_all(&word.to_le_bytes())?;
    }
    out.write_all(b"data")?;
    out.write_all(&bytes.to_le_bytes())?;
    let mut mix = vec![0i64; block];
    let mut pcm = vec![0u8; 2 * block];
    let mut active = Vec::new();
    let mut events = score.events.iter().copied().peekable();
    for base in (0..score.frames).step_by(block) {
        let end = (base + block).min(score.frames);
        let dst = &mut mix[..end - base];
        dst.fill(0);
        while let Some(&(start, id)) = events.peek() {
            if start >= end {
                break;
            }
            active.push((start, id));
            events.next();
        }
        active.retain(|&(start, id)| {
            let clip = &score.clips[id];
            let src = &clip[base.saturating_sub(start)..];
            let offset = start.saturating_sub(base);
            for (d, &s) in dst[offset..].iter_mut().zip(src) {
                *d += i64::from(s);
            }
            src.len() > dst.len() - offset
        });
        let buf = &mut pcm[..2 * dst.len()];
        for (&s, pair) in dst.iter().zip(buf.chunks_exact_mut(2)) {
            pair.copy_from_slice(&(s.clamp(-32768, 32767) as i16).to_le_bytes());
        }
        out.write_all(buf)?;
    }
    out.flush()
}

pub fn run(input: &str, output: &str) -> Result<(), String> {
    let score = parse(&std::fs::read_to_string(input).map_err(|e| e.to_string())?)?;
    let file = std::fs::OpenOptions::new()
        .create_new(true)
        .write(true)
        .open(output)
        .map_err(|e| format!("{output}: {e}"))?;
    render(&score, 512, io::BufWriter::new(file)).map_err(|e| e.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn boundaries_and_final_clipping() {
        let s = parse("length 1300\nclip a 30000 -30000 100\nclip b -25000 25000\nat 126 a\nat 126 a\nat 126 b\nat 511 a\nat 1299 b").unwrap();
        let mut expected = vec![0i16; 1300];
        expected[126..129].copy_from_slice(&[32767, -32768, 200]);
        expected[511..514].copy_from_slice(&[30000, -30000, 100]);
        expected[1299] = -25000;
        let bytes: Vec<_> = expected.iter().flat_map(|x| x.to_le_bytes()).collect();
        for n in [1, 64, 127, 512, 4096] {
            let mut out = Vec::new();
            render(&s, n, &mut out).unwrap();
            assert_eq!(&out[44..], bytes);
        }
    }

    #[test]
    fn rejects_invalid_scores() {
        for text in [
            "",
            "length 2147483647",
            "length 1\nat 0 x",
            "length 3\nclip x 32768",
            "length 3\nclip a 1\nat 2 a\nat 1 a",
            "length 2\nclip a 0\nat 2 a",
        ] {
            assert!(parse(text).is_err());
        }
    }
}
