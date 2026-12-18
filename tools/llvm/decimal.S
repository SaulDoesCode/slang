# Linux x86-64 scalar formatter for elf.s. Entry xmm0 = binary64.
# Exit rdi = end of framed text at rsp. Clobbers all scratch registers.
# Exact digit generation with integer lower and upper rounding margins.
# 18 limbs cover 1076 denominator bits plus normalization and 17 digits.
.intel_syntax noprefix
.text
sub rsp, 384
mov word ptr [rsp], 0x200a
lea rdi, [rsp+2]
movq rax, xmm0
mov rdx, rax
shl rdx, 1
jnz nonzero
mov al, '0'
stosb
jmp done
nonzero:
mov rcx, rdx
shr rcx, 53
shl rdx, 11
shr rdx, 12
cmp ecx, 2047
jne sign
test rdx, rdx
jz sign
mov eax, 0x4e614e
jmp special
sign:
test rax, rax
jns positive
mov al, '-'
stosb
positive:
cmp ecx, 2047
jne finite
mov eax, 0x666e69
special:
stosd
dec rdi
jmp done
finite:
mov r15, rdi
sub rsp, 768
mov rbp, rsp
mov rdi, rsp
mov r8d, ecx
xor eax, eax
mov ecx, 96
rep stosq
# R, S, lower, upper, S-R, digits at offsets 0,144,288,432,576,720
mov byte ptr [rbp+144], 4
mov byte ptr [rbp+288], 2
mov byte ptr [rbp+432], 2
test r8d, r8d
jz subnormal
test rdx, rdx
jnz normal
cmp r8d, 1
je normal
dec byte ptr [rbp+288]
normal:
bts rdx, 52
jmp exponent
subnormal:
inc r8d
exponent:
mov r14d, edx
and r14d, 1
shl rdx, 2
mov [rbp], rdx
sub r8d, 1075
mov ebx, 2
jz normalize
js denominator
numerator:
call scale
dec r8d
jnz numerator
jmp normalize
denominator:
lea rsi, [rbp+144]
call times
inc r8d
jnz denominator
normalize:
mov ebx, 10
xor r12d, r12d
large:
call compare
jb small
lea rsi, [rbp+144]
call times
inc r12d
jmp large
small:
call scale
dec r12d
call compare
jb small
lea r13, [rbp+720]
digit:
mov byte ptr [r13], '0'
divide:
call compare
jb remainder
mov rdi, rbp
lea rsi, [rbp+144]
call subtract
inc byte ptr [r13]
jmp divide
remainder:
inc r13
lea rdi, [rbp+576]
lea rsi, [rbp+144]
mov ecx,18
rep movsq
lea rdi,[rbp+576]
mov rsi,rbp
call subtract
# Accept a midpoint only if the binary significand is even.
mov rsi, rbp
lea rdi,[rbp+288]
call cmpbig
setb r8b
sete al
or r8b,al
test r14d,r14d
jz high
xor r8b,al
high:
lea rsi,[rbp+576]
lea rdi,[rbp+432]
call cmpbig
jb upper
ja lower
test r14d,r14d
jz upper
lower:
test r8b,r8b
jnz render
call scale
jmp digit
upper:
test r8b,r8b
jz roundup
mov rsi,rbp
lea rdi,[rbp+576]
call cmpbig
jb render
# Both choices round-trip. Match Slang's upward decimal tie.
roundup:
lea rax,[rbp+720]
carry:
inc byte ptr [r13-1]
cmp byte ptr [r13-1], '9'
jbe render
dec r13
cmp r13,rax
jne carry
inc r12d
mov byte ptr [r13], '1'
inc r13
render:
mov rdi,r15
lea rsi,[rbp+720]
test r12d,r12d
jns digits
mov ax,0x2e30
stosw
mov ecx,-1
sub ecx,r12d
mov al,'0'
rep stosb
jmp copy
digits:
movsb
cmp rsi,r13
je zeros
dec r12d
jns digits
mov al,'.'
stosb
copy:
mov rcx,r13
sub rcx,rsi
rep movsb
jmp release
zeros:
mov ecx,r12d
mov al,'0'
rep stosb
release:
add rsp,768
jmp done
scale:
mov rsi,rbp
call times
lea rsi,[rbp+288]
call times
lea rsi,[rbp+432]
times:
mov ecx,18
xor edi,edi
multiply:
mov rax,[rsi]
mul rbx
add rax,rdi
adc rdx,0
mov rdi,rdx
mov [rsi],rax
add rsi,8
loop multiply
ret
compare:
mov rsi,rbp
lea rdi,[rbp+144]
cmpbig:
mov ecx,18
next:
mov rax,[rsi+rcx*8-8]
cmp rax,[rdi+rcx*8-8]
loope next
ret
subtract:
mov ecx,18
clc
minus:
mov rax,[rsi]
sbb [rdi],rax
lea rsi,[rsi+8]
lea rdi,[rdi+8]
loop minus
ret
done:
