# Optional prefix for walk$ after the cursor and scan count are loaded.
# Keep rbx, r12d, r8d, r14d live. Return r15 = data, r9d = byte length.
# Invalid hex gives a zero length so the original cursor survives.
.intel_syntax noprefix
.text
push r8
mov eax, 9
xor edi, edi
mov esi, 16777216
mov edx, 3
mov r10d, 34
mov r8, -1
xor r9d, r9d
syscall
test rax, rax
jns mapped
mov edi, 1
mov eax, 60
syscall
mapped:
pop r8
mov r15, rax
sub rsp, 4096
mov rsi, rsp
mov edx, 4096
mov r10d, -1
xor ebp, ebp
read:
xor eax, eax
syscall
cmp rax, -4
je read
test rax, rax
js invalid
jz done
xor ecx, ecx
next:
movzx r11d, byte ptr [rsi+rcx]
cmp r11b, 10
je done
cmp r11b, 13
je cr
test ebp, ebp
jnz bad
sub r11d, 48
cmp r11d, 9
jbe digit
or r11d, 32
sub r11d, 49
cmp r11d, 5
ja bad
add r11d, 10
digit:
test r10d, r10d
js high
cmp r9d, 16777216
jae bad
or r10d, r11d
mov byte ptr [r15+r9], r10b
inc r9d
mov r10d, -1
jmp advance
high:
mov r10d, r11d
shl r10d, 4
jmp advance
cr:
or ebp, 1
jmp advance
bad:
mov ebp, 2
advance:
inc ecx
cmp ecx, eax
jb next
jmp read
done:
cmp ebp, 2
jae invalid
test r10d, r10d
js ready
invalid:
.ifdef CHECKED
mov edi, 1
mov eax, 60
syscall
.else
xor r9d, r9d
.endif
ready:
add rsp, 4096
