// Link the emitted Slang map directly to keep CLI startup out of both timings.
use std::hint::black_box;
use std::time::Instant;

extern "C" {
    fn guard_alert(scores: *mut f64, len: usize, rise: f64, close: f64);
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
    navigation();
    let scores: Vec<_> = (0..=900).map(f64::from).collect();
    for rise in 0..=38 {
        for close in [0.0, 1.0] {
            let mut a = scores.clone();
            let mut b = scores.clone();
            apply(guard_alert, &mut a, rise.into(), close);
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
                let map: Map = [guard_alert as Map, rust][index];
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

type PathMap = unsafe extern "C" fn(*mut f64, usize, f64, f64, f64);
extern "C" {
    fn guard_path(east: *mut f64, len: usize, west: f64, south: f64, north: f64);
    fn guard_route(zone: *mut f64, len: usize, goal: f64, distance: f64, across: f64, along: f64);
}

#[inline(never)]
unsafe extern "C" fn rust_path(east: *mut f64, len: usize, w: f64, s: f64, n: f64) {
    for e in std::slice::from_raw_parts_mut(east, len) {
        let best = e.min(w).min(s).min(n);
        *e = if best >= 512.0 {
            0.0
        } else if *e == best {
            1.0
        } else if w == best {
            2.0
        } else if s == best {
            3.0
        } else {
            4.0
        };
    }
}

fn navigation() {
    let costs = [0.0, 1.0, 10.0, 127.0, 284.0, 512.0];
    let mut checks = 0;
    for w in costs {
        for s in costs {
            for n in costs {
                let mut a: Vec<_> = (0..=512).map(f64::from).collect();
                let mut b = a.clone();
                unsafe {
                    guard_path(a.as_mut_ptr(), a.len(), w, s, n);
                    rust_path(b.as_mut_ptr(), b.len(), w, s, n);
                }
                assert_eq!(a, b);
                checks += a.len();
            }
        }
    }
    println!("{checks} path choices matched");
    for goal in [0.0, 1.0, 2.0] {
        for distance in [0.0, 0.42, 0.43] {
            for across in [0.0, 0.18, 0.19] {
                for along in [-0.1, 0.18, 0.19] {
                    let mut a = [0.0, 1.0, 2.0];
                    unsafe { guard_route(a.as_mut_ptr(), a.len(), goal, distance, across, along) }
                    let stair = match goal as i32 {
                        0 => 4.,
                        1 => 3.,
                        _ => 2.,
                    };
                    let ground = if goal == 0. {
                        0.
                    } else if distance > 0.42 {
                        1.
                    } else {
                        stair
                    };
                    let deck = if goal == 2. {
                        3.
                    } else if across > 0.18 || along > 0.18 {
                        2.
                    } else {
                        stair
                    };
                    assert_eq!(a, [ground, stair, deck]);
                }
            }
        }
    }
    println!("243 floor transitions matched");
    let mut samples = [Vec::new(), Vec::new()];
    for trial in 0..12 {
        for index in [trial % 2, 1 - trial % 2] {
            let map = black_box([guard_path as PathMap, rust_path][index]);
            let start = Instant::now();
            for i in 0..500_000 {
                let mut pair = [(i % 19) as f64, (i % 7) as f64];
                unsafe { map(pair.as_mut_ptr(), 2, 8., (i % 11) as f64, 3.) }
                black_box(pair);
            }
            let ns = start.elapsed().as_secs_f64() * 2000.;
            if trial > 0 {
                samples[index].push(ns);
            }
        }
    }
    for xs in &mut samples {
        xs.sort_by(f64::total_cmp);
    }
    println!(
        "Two path choices including input setup, median ns/batch: Slang {:.2}, Rust {:.2}",
        samples[0][5], samples[1][5]
    );
}
