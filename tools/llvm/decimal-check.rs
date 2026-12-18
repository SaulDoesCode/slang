// Differential test only. No assembler or host formatter enters the ELF.
#![allow(bad_asm_style)]
std::arch::global_asm!(
    r#"
.global render_test
render_test:
push rbx
push rbp
push r12
push r13
push r14
push r15
push rdi
.global formatter_begin
formatter_begin:
"#,
    include_str!("decimal.S"),
    r#"
.global formatter_end
formatter_end:
sub rdi,rsp
mov rax,rdi
mov rcx,rdi
mov rdi,[rsp+384]
mov rsi,rsp
rep movsb
add rsp,392
pop r15
pop r14
pop r13
pop r12
pop rbp
pop rbx
ret
"#
);
extern "C" {
    static formatter_begin: u8;
    static formatter_end: u8;
    fn render_test(out: *mut u8, x: f64) -> usize;
}
fn main() {
    let image = std::fs::read(std::env::args().nth(1).unwrap()).unwrap();
    // Both labels delimit the same position-independent instruction sequence.
    let code = unsafe {
        let start = std::ptr::addr_of!(formatter_begin);
        let end = std::ptr::addr_of!(formatter_end);
        std::slice::from_raw_parts(start, end as usize - start as usize)
    };
    assert!(
        image.windows(code.len()).any(|w| w == code),
        "ELF printer differs from decimal.S"
    );
    let mut x = 8123147u64;
    for i in 0..50000 {
        x = x.wrapping_mul(6364136223846793005).wrapping_add(1);
        let v = f64::from_bits(if i < 2048 {
            i << 52
        } else if i < 4096 {
            ((i - 2048) << 52).saturating_sub(1)
        } else {
            x
        });
        let mut out = [0u8; 384];
        let n = unsafe { render_test(out.as_mut_ptr(), v) };
        assert_eq!(
            std::str::from_utf8(&out[2..n]).unwrap(),
            if v == 0. {
                "0".to_string()
            } else {
                v.to_string()
            },
            "{v:?}"
        );
    }
}
