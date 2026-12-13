#[inline(never)]
fn transform(values: &mut [f64], rounds: usize) {
    for _ in 0..rounds {
        for x in &mut *values {
            *x = (*x * 2.0 + 1.0) / 3.0;
        }
    }
}

fn main() {
    let mut args = std::env::args().skip(1);
    let count: usize = args.next().unwrap().parse().unwrap();
    let rounds = args.next().unwrap().parse().unwrap();
    let mut xs: Vec<f64> = (0..count).map(|n| n as f64).collect();
    transform(&mut xs, rounds);
    if args.next().as_deref() == Some("dump") {
        print!("\n {}", xs.iter().map(f64::to_string).collect::<Vec<_>>().join(" "));
    }
    print!("\n {}\n {}", xs.len(), xs[5]);
}
