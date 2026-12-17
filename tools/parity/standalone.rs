// Linux x86-64. Build the standalone odd sum first (see BACKENDS.md).
// Compare the emitted arithmetic itself, excluding startup, IO and formatting.
use std::{
    arch::{asm, global_asm},
    hint::black_box,
    time::Instant,
};

#[allow(dead_code)]
#[path = "odd_sum.rs"]
mod reference;

// Only these instructions may run under this harness's register contract.
// Fail compilation if a new emitter changes the offset or kernel.
const IMAGE: &[u8] = include_bytes!("../../target/odd-bench");
const _: () = {
    let expected = [0x4c, 0x89, 0xe8, 0x49, 0x0f, 0xaf, 0xc5];
    let mut i = 0;
    while i < expected.len() {
        assert!(IMAGE[133 + i] == expected[i]);
        i += 1;
    }
};

global_asm!(
    r#"
.text
.p2align 4
slang_odd:
.incbin "target/odd-bench",133,7
ret
"#
);
extern "C" {
    fn slang_odd();
}

#[inline(always)]
fn invoke(kernel: *const (), n: u32) -> u64 {
    let value: u64;
    // Both calling conventions receive the same positive or zero input.
    // The two verified Slang instructions read r13 and return in rax.
    // rustc handles SysV call clobbers and stack alignment.
    unsafe {
        asm!("call {kernel}", kernel=in(reg) kernel,
             in("r13") u64::from(n), in("rdi") u64::from(n),
             lateout("rax") value, clobber_abi("C"));
    }
    value
}

fn main() {
    const N: u32 = 1 << 20;
    const ROUNDS: usize = 31;
    let kernels = [
        slang_odd as *const (),
        reference::odd_sum as *const (),
        reference::square as *const (),
    ];
    for n in 0..=N {
        for f in kernels {
            assert_eq!(invoke(f, n), u64::from(n).pow(2));
        }
    }
    let mut samples = [[0u128; ROUNDS]; 3];
    for round in 0..ROUNDS {
        for i in 0..3 {
            let k = (round + i) % 3;
            let f = black_box(kernels[k]);
            let mut sum = 0u64;
            let start = Instant::now();
            for n in 0..N {
                sum += invoke(f, n);
            }
            black_box(sum);
            samples[k][round] = start.elapsed().as_nanos();
        }
    }
    for (name, mut times) in ["Slang", "Rust iterator", "Rust square"]
        .into_iter()
        .zip(samples)
    {
        times.sort_unstable();
        println!(
            "{name}: {:.3} ns/call (median, including indirect call)",
            times[ROUNDS / 2] as f64 / N as f64
        );
    }
}
