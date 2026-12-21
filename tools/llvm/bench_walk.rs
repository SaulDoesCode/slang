#![allow(bad_asm_style)]
// rustc -O tools/llvm/bench_walk.rs -o target/bench-walk
// target/bench-walk target/walk   (the standalone byte-walk.s image)
// Add --cfg tally and supply the standalone byte-count.s image to
// measure full scans on sparse and dense overlapping matches.
use std::convert::TryInto;
use std::{hint::black_box, time::Instant};
// Use --cfg weights with byte-score.s to compare both signed totals.
#[cfg(weights)]
std::arch::global_asm!(".set BENCH,1", ".set WEIGHTS,1", include_str!("walk.S"));
#[cfg(not(any(tally, weights)))]
std::arch::global_asm!(".set BENCH,1", include_str!("walk.S"));
#[cfg(tally)]
std::arch::global_asm!(
    ".set BENCH,1",
    ".set TALLY,1",
    ".set OFFSETS,1",
    include_str!("walk.S")
);

#[repr(C)]
#[derive(Debug, PartialEq, Eq)]
struct Totals(u64, i64);

extern "C" {
    static bench_scan: u8;
    static bench_done: u8;
    #[cfg(weights)]
    fn walk_loop(table: *const u8, input: *const u8, len: u32, width: u32) -> Totals;
    #[cfg(not(weights))]
    fn walk_loop(table: *const u8, input: *const u8, len: u32, width: u32) -> u64;
}

#[inline(never)]
fn rust(table: &[u8], input: &[u8], width: usize) -> Totals {
    let mut score = 0;
    let mut state = 0;
    let mut result = 0u64;
    for &b in input {
        let slot = state * width + table[b as usize] as usize;
        let i = 256 + 2 * slot;
        let cell = u16::from_le_bytes([table[i], table[i + 1]]);

        state = (cell & 32767) as usize;
        if cfg!(weights) {
            if cell >= 32768 {
                let start = 280 + state * 8;
                let pair = &table[start..start + 8];
                result =
                    result.wrapping_add(i32::from_le_bytes(pair[..4].try_into().unwrap()) as u64);
                score += i32::from_le_bytes(pair[4..].try_into().unwrap()) as i64;
            }
        } else if cfg!(tally) {
            result += (cell >> 15) as u64;
        } else {
            result += 1;
            if cell >= 32768 {
                break;
            }
        }
    }
    if cfg!(any(tally, weights)) {
        Totals(result, score)
    } else {
        Totals((result << 32) | state as u64, 0)
    }
}

fn main() {
    let elf = std::fs::read(std::env::args().nth(1).unwrap()).unwrap();
    let end = if cfg!(weights) { 437 } else { 405 };
    let table = &elf[125..end];
    // Validate all 4 x 3 transitions before passing the table to assembly.
    assert!(table[..256].iter().all(|&b| b < 3));
    assert!(table[256..280].chunks_exact(2).all(|pair| {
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
    assert!(elf[end..].windows(native.len()).any(|w| w == native));
    if cfg!(weights) {
        let mut sparse = b"xxbb".repeat(262144);
        sparse.extend_from_slice(b"aba");
        measure("sparse", table, &sparse, Totals(1, -1));
        let mut dense = b"ab".repeat(524288);
        dense.push(b'a');
        measure("dense", table, &dense, Totals(524288, 2 - 3 * 524288));
        return;
    }
    let mut sparse = b"aabbaxbb".repeat(131072);
    sparse.extend_from_slice(b"aba");
    let expected = if cfg!(tally) {
        1
    } else {
        ((sparse.len() as u64) << 32) | 3
    };
    measure("sparse", table, &sparse, Totals(expected, 0));
    if cfg!(tally) {
        let mut dense = b"ab".repeat(524288);
        dense.push(b'a');
        measure("dense", table, &dense, Totals(524288, 0));
    }
}

fn measure(case: &str, table: &[u8], input: &[u8], expected: Totals) {
    let run = |asm| {
        let data = black_box(input);
        if asm {
            let result = unsafe { walk_loop(table.as_ptr(), data.as_ptr(), data.len() as u32, 3) };
            #[cfg(not(weights))]
            let result = Totals(result, 0);
            result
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
