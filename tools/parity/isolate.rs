// Hold arithmetic fixed while changing ownership and scheduling one at a time.
// Build with rustc --edition=2021 -O -Ctarget-cpu=native tools/parity/isolate.rs
use std::{hint::black_box, sync::Arc, thread, time::Instant};

#[inline(never)]
fn kernel(xs: &mut [f64]) {
    for x in xs {
        *x = (*x * 2.0 + 1.0) / 3.0;
    }
}

#[derive(Clone, Copy, Debug)]
enum Mode {
    Unique,
    Shared,
    Spawn,
    Scoped,
    Reuse,
}

fn sample(mode: Mode, n: usize, rounds: usize, workers: usize, expected: &[f64]) -> f64 {
    let mut col = Arc::new((0..n).map(|i| i as f64).collect::<Vec<_>>());
    let chunk = n.div_ceil(workers);
    let start = Instant::now();
    match mode {
        Mode::Unique => {
            for _ in 0..rounds {
                kernel(Arc::make_mut(&mut col).as_mut_slice());
            }
        }
        Mode::Shared => {
            for _ in 0..rounds {
                let reader = Arc::clone(&col);
                kernel(Arc::make_mut(&mut col).as_mut_slice());
                black_box(reader);
            }
        }
        Mode::Spawn | Mode::Scoped => {
            let size = if matches!(mode, Mode::Spawn) {
                n
            } else {
                chunk
            };
            for _ in 0..rounds {
                thread::scope(|scope| {
                    for part in Arc::make_mut(&mut col).chunks_mut(size) {
                        scope.spawn(move || kernel(part));
                    }
                });
            }
        }
        // Only legal for independent indices with no intermediate observers.
        Mode::Reuse => thread::scope(|scope| {
            for part in Arc::make_mut(&mut col).chunks_mut(chunk) {
                scope.spawn(move || {
                    for _ in 0..rounds {
                        kernel(part);
                    }
                });
            }
        }),
    }
    let elapsed = start.elapsed().as_secs_f64() * 1e3;
    assert!(col
        .iter()
        .zip(expected)
        .all(|(a, b)| a.to_bits() == b.to_bits()));
    elapsed
}

fn main() {
    let workers = thread::available_parallelism().unwrap().get();
    let rounds = 32;
    let mut modes = [
        Mode::Unique,
        Mode::Shared,
        Mode::Spawn,
        Mode::Scoped,
        Mode::Reuse,
    ];
    println!("lanes,workers,rounds,repeat,mode,ms");
    for n in [65536, 1_000_000] {
        let mut expected: Vec<_> = (0..n).map(|i| i as f64).collect();
        for _ in 0..rounds {
            kernel(&mut expected);
        }
        for i in 0..=10 {
            for mode in modes {
                let ms = sample(mode, n, rounds, workers, &expected);
                if i > 0 {
                    println!("{n},{workers},{rounds},{i},{mode:?},{ms:.6}");
                }
            }
            modes.rotate_left(1);
        }
    }
}
