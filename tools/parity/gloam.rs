// Link the emitted Slang map directly to keep CLI startup out of both timings.
use std::hint::black_box;
use std::time::Instant;

extern "C" {
    fn s3_map_0(scores: *mut f64, len: usize, rise: f64, close: f64);
}

type Map = unsafe extern "C" fn(*mut f64, usize, f64, f64);

#[inline(never)]
unsafe extern "C" fn rust(scores: *mut f64, len: usize, rise: f64, close: f64) {
    for score in std::slice::from_raw_parts_mut(scores, len) {
        *score = if rise > 0.0 {
            (*score + rise + close * 48.0).min(900.0)
        } else {
            (*score - 14.0).max(0.0)
        };
    }
}

fn apply(map: Map, scores: &mut [f64], rise: f64, close: f64) {
    // Both ABIs update exactly len contiguous doubles.
    unsafe { map(scores.as_mut_ptr(), scores.len(), rise, close) }
}

fn measure(map: Map, n: usize, repetitions: usize, trace: &[(f64, f64)]) -> f64 {
    let mut xs: Vec<_> = (0..n).map(|i| (i % 901) as f64).collect();
    let map = black_box(map);
    let start = Instant::now();
    for _ in 0..repetitions {
        for &(rise, close) in trace {
            apply(map, &mut xs, rise, close);
        }
    }
    black_box(xs.as_slice());
    start.elapsed().as_secs_f64() * 1e9 / (repetitions * trace.len()) as f64
}

fn main() {
    let scores: Vec<_> = (0..=900).map(f64::from).collect();
    for rise in 0..=38 {
        for close in [0.0, 1.0] {
            let mut a = scores.clone();
            let mut b = scores.clone();
            apply(s3_map_0, &mut a, rise.into(), close);
            apply(rust, &mut b, rise.into(), close);
            assert_eq!(a, b);
        }
    }
    println!("70,278 transitions matched");
    // Alternating exposure, close contact and lost sight. One input per batch.
    let trace: Vec<_> = (0..128)
        .map(|i| match i % 32 {
            0..=7 => (8.0 + (i % 16) as f64 * 2.0, 0.0),
            8 => (12.0, 1.0),
            _ => (0.0, 0.0),
        })
        .collect();
    for n in [2, 64, 4096] {
        let repetitions = 1 + 5000000 / (trace.len() * n);
        let mut times = [Vec::new(), Vec::new()];
        for trial in 0..12 {
            for index in [trial % 2, 1 - trial % 2] {
                let map: Map = [s3_map_0 as Map, rust][index];
                let ns = measure(map, n, repetitions, &trace);
                if trial > 0 {
                    times[index].push(ns);
                }
            }
        }
        for group in &mut times {
            group.sort_by(f64::total_cmp);
        }
        println!(
            "{n} scores, median ns/batch: Slang {:.2}, Rust {:.2}",
            times[0][5], times[1][5]
        );
    }
}
