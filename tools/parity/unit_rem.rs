#[no_mangle]
pub unsafe extern "C" fn rust_map(xs: *mut f64, len: usize) {
    // The benchmark passes an exclusive, aligned slice of exactly len doubles.
    for x in unsafe { std::slice::from_raw_parts_mut(xs, len) } {
        *x = x.rem_euclid(1.0);
    }
}
