# Linux x86-64 standalone line reduction. Count runs of non-whitespace
# Unicode scalars, retaining the decoder across 4096-byte reads.
# Push the count under argc for the existing reduction continuation.
.intel_syntax noprefix
.text
sub rsp,4096
xor r8d,r8d                  # fields
xor r9d,r9d                  # inside field
xor r10d,r10d                # remaining continuation bytes
mov rsi,rsp
read_chunk:
xor eax,eax
xor edi,edi
mov edx,4096
syscall
cmp rax,-4
je read_chunk
test rax,rax
js failed
jz eof
mov rdi,rax
xor ecx,ecx
next:
movzx eax,byte ptr [rsi+rcx]
inc ecx
test r10d,r10d
jnz continuation
cmp eax,10
je done
cmp eax,128
jb classify
cmp eax,194
jb invalid
mov r10d,1
mov r12d,128
mov ebx,eax
and ebx,31
cmp eax,224
jb advance
inc r10d
mov r12d,2048
and ebx,15
cmp eax,240
jb advance
cmp eax,244
ja invalid
inc r10d
mov r12d,65536
and ebx,7
jmp advance
continuation:
sub eax,128
cmp eax,63
ja invalid
shl ebx,6
or ebx,eax
dec r10d
jnz advance
mov eax,ebx
cmp eax,r12d
jb invalid
cmp eax,0x10ffff
ja invalid
lea edx,[rax-0xd800]
cmp edx,0x7ff
jbe invalid
classify:
cmp eax,32
je space
lea edx,[rax-9]
cmp edx,4
jbe space
cmp eax,128
jb word_start
cmp eax,0x85
je space
cmp eax,0xa0
je space
cmp eax,0x1680
je space
lea edx,[rax-0x2000]
cmp edx,10
jbe space
cmp eax,0x2028
je space
cmp eax,0x2029
je space
cmp eax,0x202f
je space
cmp eax,0x205f
je space
cmp eax,0x3000
je space
word_start:
test r9d,r9d
jnz advance
inc r8
mov rax,r8
shr rax,32
jnz failed
mov r9d,1
jmp advance
space:
xor r9d,r9d
advance:
cmp rcx,rdi
jb next
jmp read_chunk
failed:
mov edi,1
mov eax,60
syscall
eof:
test r10d,r10d
jz done
invalid:
xor r8d,r8d
done:
add rsp,4096
push r8
push qword ptr [rsp+8]
