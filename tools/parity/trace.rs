// Read the same one-key-per-map log as trace.s.
use std::io::{self, Write};
fn main() {
    let args: Vec<_> = std::env::args().collect();
    let mut xs: Vec<f64> = (0..args[1].parse::<usize>().unwrap())
        .map(|i| i as f64)
        .collect();
    let keys: Vec<_> = args[2].split_whitespace().collect();
    let mut out = io::BufWriter::new(io::stdout().lock());
    for (i, key) in keys.iter().enumerate() {
        let delta = match *key {
            "0" => 3.0,
            "1" => 5.0,
            "2" => 7.0,
            "3" => 11.0,
            _ => panic!("bad key"),
        };
        for x in &mut xs {
            *x += delta;
        }
        if args[3] == "all" || i + 1 == keys.len() {
            write!(out, "\n ").unwrap();
            for (j, x) in xs.iter().enumerate() {
                if j != 0 {
                    write!(out, " ").unwrap();
                }
                write!(out, "{x}").unwrap();
            }
        }
    }
}
