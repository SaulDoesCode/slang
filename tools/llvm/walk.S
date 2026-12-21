# Reference for walk$ in elf.s. After call over the data, the stack
# holds its address. The stage substitutes the marked immediates.
# Assemble from the repo root. Set LIVE=1 for stdin, PROGRESS=1 for
# cursor-controlled termination, and THREE=1 for the example row width.
# Set TALLY=1, OFFSETS=1 and CHECKED=1 for the checked count example.
.intel_syntax noprefix
.text
.ifdef BENCH
.global walk_loop
walk_loop:
push rbx
push r12
push r15
mov rbx, rdi
mov r15, rsi
mov r9d, edx
mov r10d, ecx
mov r11, r8
xor r12d, r12d
xor r8d, r8d
.ifdef TALLY
push r14
xor r14d, r14d
.endif
.ifdef WEIGHTS
push r14
push r13
push rbp
lea r13, [rbx+r11] # table-relative weight offset from the fifth argument
xor ebp, ebp
xor r14d, r14d
.endif
.global bench_scan, bench_done
bench_scan:
.else
pop rbx
sub rsp, 32
mov r12d, 0x11111111 # offset
mov r8d, 0x22222222 # state
mov r14d, 0x33333333 # scans
.ifdef LIVE
.include "tools/llvm/walk_input.S"
.else
mov r9d, 0x55555555 # input length
lea r15, [rbx+0x77777777] # input
.endif
mov r10d, 0x66666666 # row width
.ifdef WEIGHTS
# Two signed i32 weights per state, after the input.
lea r13, [rbx+0x55555555]
xor ebp, ebp
.endif
.endif
.ifdef CHECKED
cmp r12d, r9d
jbe scan
mov edi, 1
mov eax, 60
syscall
.endif
.ifdef PROGRESS
cmp r12d, r9d
jae success
.endif
scan:
cmp r12d, r9d
jae emit
movzx eax, byte ptr [r15+r12]
inc r12d
movzx eax, byte ptr [rbx+rax]
.ifndef OFFSETS
.ifdef THREE
lea r8d, [r8+r8*2] # width 3 in byte-walk.s
.else
.ifdef SHIFT
shl r8d, SHIFT
.else
imul r8d, r10d
.endif
.endif
.endif
add eax, r8d
movzx r8d, word ptr [rbx+rax*2+256]
btr r8d, 15
.ifdef WEIGHTS
.ifndef UNCONDITIONAL
jnc scan
.endif
movsxd rax, dword ptr [r13+r8*8]
add r14, rax
movsxd rax, dword ptr [r13+r8*8+4]
add rbp, rax
jmp scan
emit:
.ifdef BENCH
bench_done:
mov rax, r14
mov rdx, rbp
pop rbp
pop r13
pop r14
pop r15
pop r12
pop rbx
ret
.else
add rsp, 32
push rbp
push r14
push qword ptr [rsp+16]
.endif
.else
.ifdef TALLY
# The compiler proves that the increment depends only on the stop bit.
# Accumulate carry directly and keep the kernel argc at the stack top.
adc r14d, 0
jmp scan
emit:
.ifdef BENCH
bench_done:
mov eax, r14d
pop r14
pop r15
pop r12
pop rbx
ret
.else
add rsp, 32
push r14
push qword ptr [rsp+8]
.endif
.else
jnc scan
emit:
.ifdef BENCH
bench_done:
mov eax, r12d
shl rax, 32
or rax, r8
pop r15
pop r12
pop rbx
ret
.else
lea rsi, [rsp+32]
mov ecx, 10
mov eax, r8d
call digits
mov eax, r12d
call digits
dec rsi
mov byte ptr [rsi], 10
lea rdx, [rsp+32]
sub rdx, rsi
mov edi, 1
write:
mov eax, 1
syscall
cmp rax, -4
je write
test rax, rax
jle exit
add rsi, rax
sub rdx, rax
jne write
.ifdef PROGRESS
cmp r12d, r9d
jb scan
.else
dec r14d
jne scan
.endif
success:
xor edi, edi
exit:
mov eax, 60
syscall
digits:
xor edx, edx
div ecx
add dl, 48
dec rsi
mov [rsi], dl
test eax, eax
jne digits
dec rsi
mov byte ptr [rsi], 32
ret
.endif
.endif
.endif
