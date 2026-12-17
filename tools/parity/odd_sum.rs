// Compile the iterator and the hand simplification under identical flags.
#[no_mangle]
pub extern "C" fn odd_sum(n: u32) -> u64 {
    (0..u64::from(n)).map(|i| 2 * i + 1).sum()
}

#[no_mangle]
pub extern "C" fn square(n: u32) -> u64 {
    u64::from(n) * u64::from(n)
}

fn main() {
    let n = (std::env::args_os().count() - 1) as u32;
    let total = odd_sum(n);
    assert_eq!(total, square(n));
    print!("\n {total}");
}
