#![allow(bad_asm_style)]
// rustc -O tools/llvm/bench_walk.rs -o target/bench-walk
// target/bench-walk target/walk   (the standalone byte-walk.s image)
// Add --cfg tally and supply the standalone byte-count.s image to
// measure full scans on sparse and dense overlapping matches.
use std::convert::TryInto;
use std::{hint::black_box, time::Instant};
// Use --cfg weights with byte-score.s to compare both signed totals.
std::arch::global_asm!(
    ".set BENCH,1",
    ".if {unconditional}", ".set UNCONDITIONAL,1", ".endif",
    ".if {weights}", ".set WEIGHTS,1", ".endif",
    ".if {tally}", ".set TALLY,1", ".endif",
    ".if {offsets}", ".set OFFSETS,1", ".endif",
    ".if {three}", ".set THREE,1", ".endif",
    ".if {power}", ".set SHIFT,{shift}", ".endif",
    include_str!("walk.S"),
    unconditional = const cfg!(all(weights, not(sparse_weights))) as usize,
    weights = const cfg!(weights) as usize,
    tally = const cfg!(tally) as usize,
    offsets = const cfg!(all(tally, not(ids))) as usize,
    three = const (WIDTH == 3) as usize,
    power = const WIDTH.is_power_of_two() as usize,
    shift = const WIDTH.trailing_zeros(),
);

#[repr(C)]
#[derive(Debug, PartialEq, Eq)]
struct Totals(u64, i64);

extern "C" {
    static bench_scan: u8;
    static bench_done: u8;
    #[cfg(weights)]
    fn walk_loop(table: *const u8, input: *const u8, len: u32, width: u32, pairs: usize) -> Totals;
    #[cfg(not(weights))]
    fn walk_loop(table: *const u8, input: *const u8, len: u32, width: u32, pairs: usize) -> u64;
}

// Give rustc the same static row width the Slang assembler sees.
#[cfg(wide)]
const WIDTH: usize = {
    let text = env!("WALK_WIDTH").as_bytes();
    let (mut n, mut i) = (0, 0);
    while i < text.len() {
        n = n * 10 + (text[i] - b'0') as usize;
        i += 1;
    }
    n
};
#[cfg(not(wide))]
const WIDTH: usize = 3;

#[inline(never)]
fn rust(table: &[u8], input: &[u8], pairs: usize) -> Totals {
    let width = if cfg!(all(tally, not(ids))) { 1 } else { WIDTH };
    let mut score = 0;
    let mut state = 0;
    let mut result = 0u64;
    for &b in input {
        let slot = state * width + table[b as usize] as usize;
        let i = 256 + 2 * slot;
        let cell = u16::from_le_bytes([table[i], table[i + 1]]);

        state = (cell & 32767) as usize;
        if cfg!(weights) {
            if !cfg!(sparse_weights) || cell >= 32768 {
                let start = pairs + state * 8;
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
    let (width, states) = if cfg!(wide) {
        let mut args = std::env::args()
            .skip(2)
            .map(|s| s.parse::<usize>().unwrap());
        (args.next().unwrap(), args.next().unwrap())
    } else {
        (3, 4)
    };
    assert_eq!(width, WIDTH);
    assert!((2..=256).contains(&width) && (2..=32768).contains(&states));
    let pairs = 256 + 2 * width * states;
    let end = 125 + pairs + if cfg!(weights) { 8 * states } else { 0 };
    let table = &elf[125..end];
    // Validate every class and target before handing bytes to assembly.
    let offsets = cfg!(tally) && (states - 1) * width < 32768;
    assert_eq!(offsets, cfg!(all(tally, not(ids))));
    assert!(table[..256].iter().all(|&b| (b as usize) < width));
    assert!(table[256..pairs].chunks_exact(2).all(|pair| {
        let id = (u16::from_le_bytes([pair[0], pair[1]]) & 32767) as usize;
        if offsets {
            id / width < states && id % width == 0
        } else {
            id < states
        }
    }));
    // The assembly labels delimit just the loop with no ABI wrapper.
    let native = unsafe {
        let start = std::ptr::addr_of!(bench_scan);
        let len = std::ptr::addr_of!(bench_done) as usize - start as usize;
        std::slice::from_raw_parts(start, len)
    };
    assert!(elf[end..].windows(native.len()).any(|w| w == native));
    let measure =
        |case, input: &[u8], expected| measure(case, table, input, expected, width, pairs);
    if cfg!(compact) {
        let mut seed = 73u32;
        let mut input = vec![0; 1 << 20];
        let mut expected = Totals(0, 0);
        let mut state = 0;
        for b in &mut input {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            *b = ((seed >> 24) % 31) as u8;
            state = if state < 32 { 31 * state } else { 0 } + *b as usize + 1;
            expected.0 += u64::from(state == 992);
            expected.1 -= 3 * (state as i64 & 1);
        }
        measure("weighted trie", &input, expected);
        return;
    }
    if cfg!(mixed) {
        assert!(cfg!(weights) && width == 256);
        let mut seed = 73u32;
        let mut input = vec![0; 1 << 20];
        let mut expected = Totals(0, 0);
        for b in &mut input {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            *b = (seed >> 24) as u8;
            let id = *b as usize % states;
            expected.0 += u64::from(id == states - 1);
            expected.1 -= 3 * (id as i64 & 1);
        }
        measure("mixed", &input, expected);
        return;
    }
    if cfg!(wide) {
        let len = 1 << 20;
        for (case, byte) in [("sparse", 1), ("dense", 0)] {
            let mut data = vec![byte; len];
            data[len - states + 1..].fill(0);
            let hits = if byte == 0 { len - states + 2 } else { 1 };
            let score = if cfg!(weights) { -3 * hits as i64 } else { 0 };
            measure(case, &data, Totals(hits as u64, score));
        }
        return;
    }
    if cfg!(weights) {
        let mut sparse = b"xxbb".repeat(262144);
        sparse.extend_from_slice(b"aba");
        measure("sparse", &sparse, Totals(1, -1));
        let mut dense = b"ab".repeat(524288);
        dense.push(b'a');
        measure("dense", &dense, Totals(524288, 2 - 3 * 524288));
        return;
    }
    let mut sparse = b"aabbaxbb".repeat(131072);
    sparse.extend_from_slice(b"aba");
    let expected = if cfg!(tally) {
        1
    } else {
        ((sparse.len() as u64) << 32) | 3
    };
    measure("sparse", &sparse, Totals(expected, 0));
    if cfg!(tally) {
        let mut dense = b"ab".repeat(524288);
        dense.push(b'a');
        measure("dense", &dense, Totals(524288, 0));
    }
}

fn measure(case: &str, table: &[u8], input: &[u8], expected: Totals, width: usize, pairs: usize) {
    let run = |asm| {
        let data = black_box(input);
        if asm {
            let result = unsafe {
                walk_loop(
                    table.as_ptr(),
                    data.as_ptr(),
                    data.len() as u32,
                    width as u32,
                    pairs,
                )
            };
            #[cfg(not(weights))]
            let result = Totals(result, 0);
            result
        } else {
            rust(table, data, pairs)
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
