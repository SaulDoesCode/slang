# Reference for walk$ in elf.s. After call over the data, the stack
# holds its address. The stage substitutes the six marked immediates.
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
xor r12d, r12d
xor r8d, r8d
.else
pop rbx
sub rsp, 32
mov r12d, 0x11111111 # offset
mov r8d, 0x22222222 # state
mov r14d, 0x33333333 # scans
mov r9d, 0x55555555 # input length
mov r10d, 0x66666666 # row width
lea r15, [rbx+0x77777777] # input
.endif
scan:
cmp r12d, r9d
jae emit
movzx eax, byte ptr [r15+r12]
inc r12d
movzx eax, byte ptr [rbx+rax]
.ifdef BENCH
lea r8d, [r8+r8*2] # width 3 in byte-walk.s
.else
imul r8d, r10d # elf.s substitutes LEA for widths 2, 3, 5 and 9
.endif
add eax, r8d
movzx r8d, word ptr [rbx+rax*2+256]
btr r8d, 15
jnc scan
emit:
.ifdef BENCH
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
dec r14d
jne scan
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
