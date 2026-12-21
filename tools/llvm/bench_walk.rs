#![allow(bad_asm_style)]
// rustc -O tools/llvm/bench_walk.rs -o target/bench-walk
// target/bench-walk target/walk   (the standalone byte-walk.s image)
use std::{hint::black_box, time::Instant};
std::arch::global_asm!(".set BENCH,1", include_str!("walk.S"));

extern "C" {
    fn walk_loop(table: *const u8, input: *const u8, len: u32, width: u32) -> u64;
}

#[inline(never)]
fn rust(table: &[u8], input: &[u8], width: usize) -> u64 {
    let mut state = 0;
    let mut pos = 0;
    for &b in input {
        let slot = state * width + table[b as usize] as usize;
        let i = 256 + 2 * slot;
        let cell = u16::from_le_bytes([table[i], table[i + 1]]);
        pos += 1;
        state = (cell & 32767) as usize;
        if cell >= 32768 {
            break;
        }
    }
    (pos << 32) | state as u64
}

fn main() {
    let elf = std::fs::read(std::env::args().nth(1).unwrap()).unwrap();
    let table = &elf[125..405];
    // Validate all 4 x 3 transitions before passing the table to assembly.
    assert!(table[..256].iter().all(|&b| b < 3));
    assert!(table[256..]
        .chunks_exact(2)
        .all(|pair| u16::from_le_bytes([pair[0], pair[1]]) & 32767 < 4));
    let code = &elf[410..];
    // Compare the exact loop from scan to emit against the Slang assembler.
    let start = walk_loop as *const u8;
    let native = unsafe { std::slice::from_raw_parts(start.add(23), 40) };
    assert_eq!(native, &code[42..82]);
    let mut input = b"aabbaxbb".repeat(131072);
    input.extend_from_slice(b"aba");
    let run = |asm| {
        let data = black_box(input.as_slice());
        if asm {
            unsafe { walk_loop(table.as_ptr(), data.as_ptr(), data.len() as u32, 3) }
        } else {
            rust(table, data, 3)
        }
    };
    let expected = ((input.len() as u64) << 32) | 3;
    let mut samples = [vec![], vec![]];
    for round in 0..12 {
        for i in [round % 2, 1 - round % 2] {
            let start = Instant::now();
            for _ in 0..8 {
                assert_eq!(run(i == 0), expected);
            }
            if round > 0 {
                samples[i].push(start.elapsed().as_nanos() as f64 / (8 * input.len()) as f64);
            }
        }
    }
    for (name, mut times) in ["Slang", "Rust"].iter().zip(samples) {
        times.sort_by(f64::total_cmp);
        println!("{name} median {:.3} ns/byte", times[5]);
    }
}
