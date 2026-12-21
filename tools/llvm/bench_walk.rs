#![allow(bad_asm_style)]
// rustc -O tools/llvm/bench_walk.rs -o target/bench-walk
// target/bench-walk target/walk   (the standalone byte-walk.s image)
// Add --cfg tally and supply the standalone byte-count.s image to
// measure full scans on sparse and dense overlapping matches.
use std::{hint::black_box, time::Instant};
#[cfg(not(tally))]
std::arch::global_asm!(".set BENCH,1", include_str!("walk.S"));
#[cfg(tally)]
std::arch::global_asm!(
    ".set BENCH,1",
    ".set TALLY,1",
    ".set OFFSETS,1",
    include_str!("walk.S")
);

extern "C" {
    static bench_scan: u8;
    static bench_done: u8;
    fn walk_loop(table: *const u8, input: *const u8, len: u32, width: u32) -> u64;
}

#[inline(never)]
fn rust(table: &[u8], input: &[u8], width: usize) -> u64 {
    let mut state = 0;
    let mut result = 0;
    for &b in input {
        let slot = state * width + table[b as usize] as usize;
        let i = 256 + 2 * slot;
        let cell = u16::from_le_bytes([table[i], table[i + 1]]);

        state = (cell & 32767) as usize;
        if cfg!(tally) {
            result += (cell >> 15) as u64;
        } else {
            result += 1;
            if cell >= 32768 {
                break;
            }
        }
    }
    if cfg!(tally) {
        result
    } else {
        (result << 32) | state as u64
    }
}

fn main() {
    let elf = std::fs::read(std::env::args().nth(1).unwrap()).unwrap();
    let table = &elf[125..405];
    // Validate all 4 x 3 transitions before passing the table to assembly.
    assert!(table[..256].iter().all(|&b| b < 3));
    assert!(table[256..].chunks_exact(2).all(|pair| {
        let id = u16::from_le_bytes([pair[0], pair[1]]) & 32767;
        if cfg!(tally) {
            id <= 9 && id % 3 == 0
        } else {
            id < 4
        }
    }));
    // The assembly labels delimit just the loop with no ABI wrapper.
    let native = unsafe {
        let start = std::ptr::addr_of!(bench_scan);
        let len = std::ptr::addr_of!(bench_done) as usize - start as usize;
        std::slice::from_raw_parts(start, len)
    };
    assert!(elf[405..].windows(native.len()).any(|w| w == native));
    let mut sparse = b"aabbaxbb".repeat(131072);
    sparse.extend_from_slice(b"aba");
    let expected = if cfg!(tally) {
        1
    } else {
        ((sparse.len() as u64) << 32) | 3
    };
    measure("sparse", table, &sparse, expected);
    if cfg!(tally) {
        let mut dense = b"ab".repeat(524288);
        dense.push(b'a');
        measure("dense", table, &dense, 524288);
    }
}

fn measure(case: &str, table: &[u8], input: &[u8], expected: u64) {
    let run = |asm| {
        let data = black_box(input);
        if asm {
            unsafe { walk_loop(table.as_ptr(), data.as_ptr(), data.len() as u32, 3) }
        } else {
            rust(table, data, if cfg!(tally) { 1 } else { 3 })
        }
    };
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
        println!("{case} {name} median {:.3} ns/byte", times[5]);
    }
}
