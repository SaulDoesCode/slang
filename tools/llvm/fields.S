# Linux x86-64 standalone line reduction. Count runs of non-whitespace
# Unicode scalars, retaining the decoder across 4096-byte reads.
# r13d carries the number of requested lines (1..8). Save argc, eight
# counts and eight short UTF-8 keys. FF pads keys, FE marks longer text.
# Neither byte occurs in valid UTF-8. Keep unread bytes across LF.
.intel_syntax noprefix
.text
mov rax,[rsp]
# Bit 16 requests a bounded mask. The weighted variant reserves
# two interleaved i32 columns immediately after it.
.ifdef COLUMNS
# Eight independent 32768-word rows above the saved input frame.
# Keep cursor, limit and 4096 unread bytes above the row workspace.
sub rsp,1048576+16+4096
.else
.ifdef WEIGHTED
sub rsp,262144
.endif
.endif
test r13d,65536
jz frame
sub rsp,32768
frame:
sub rsp,208
mov [rsp],rax
mov r14,rsp
.ifdef COLUMNS
.equ BUFFER,208+1048576+16
lea rsi,[r14+BUFFER]
lea rdx,[rip+resume]
mov [r14+200],rdx
.else
sub rsp,4096
mov rsi,rsp
.endif
xor ecx,ecx
xor edi,edi
new_line:
# 136..192 store a checked little-endian conversion per line.
# 65536 is invalid, 65537 is empty or waiting for a digit after +.
mov qword ptr [r14+136],65537
xor r15d,r15d                 # bytes including trailing CR
xor ebp,ebp                   # length excluding trailing CR
mov qword ptr [r14+72],-1
xor r8d,r8d                  # fields
xor r9d,r9d                  # inside field
xor r10d,r10d                # remaining continuation bytes
jmp check_buffer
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
cmp eax,10
je newline
cmp r15,8
jae long_key
mov [r14+r15+72],al
long_key:
inc r15
cmp eax,13
je decoded
# byte_le accepts ASCII digits with one optional leading plus.
# Trailing CRs are stripped. A CR followed by more text is internal.
inc rbp
cmp rbp,r15
jne bad_decimal
cmp eax,43
jne digit
cmp r15,1
je decoded
bad_decimal:
mov rbp,r15
mov dword ptr [r14+136],65536
jmp decoded
digit:
cmp eax,48
jb bad_decimal
cmp eax,57
ja bad_decimal
mov edx,[r14+136]
cmp edx,65537
jne accumulate
xor edx,edx
accumulate:
imul edx,edx,10
lea edx,[rdx+rax-48]
cmp edx,65535
ja bad_decimal
mov [r14+136],edx
decoded:
test r10d,r10d
jnz continuation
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
.ifdef COLUMNS
jmp weight
.else
.ifdef WEIGHTED
cmp r13d,65539
je mask_bit
ja ordinary
jmp weight
.else
cmp r13d,65537
jne ordinary
.endif
.endif
mask_bit:
test r9d,r9d
jnz bad_mask
cmp r8,32768
jae bad_mask
sub eax,48
cmp eax,1
ja bad_mask
mov [rsp+r8+4096+208],al
jmp ordinary
.ifdef WEIGHTED
# r9d: 2/3 after a sign, 4/5 after digits. Odd means negative.
# Accumulate in the destination itself. Check signed overflow at both
# steps, so -2147483648 works without accepting positive 2147483648.
weight:
test r9d,r9d
jnz weight_digit
.ifdef COLUMNS
cmp r8,32768
.else
cmp r8,[rsp+4096+24]
.endif
jae bad_mask
inc r8
mov r9d,2
.ifndef COLUMNS
cmp eax,43
je advance
.endif
cmp eax,45
jne weight_digit
inc r9d
jmp advance
weight_digit:
sub eax,48
cmp eax,9
ja bad_mask
test r9d,1
jz positive
neg eax
positive:
.ifdef COLUMNS
# r14 advances eight bytes per line. Scale that offset to 128 KiB.
mov rdx,r14
sub rdx,rsi
add rdx,BUFFER
shl rdx,14
lea rdx,[rdx+r8*4+208-4-BUFFER]
add rdx,rsi
# Preserve canonical Slang numeric cells. Reject -0 and leading zeros.
cmp r9d,3
jne column
test eax,eax
jz bad_mask
.else
lea rdx,[rsp+r8*8+4096+208+32768-8]
cmp r13w,2
je column
add rdx,4
.endif
column:
cmp r9d,4
jae accumulate_weight
add r9d,2
mov [rdx],eax
jmp advance
accumulate_weight:
.ifdef COLUMNS
cmp dword ptr [rdx],0
je bad_mask
.endif
imul ebx,[rdx],10
jo bad_mask
add eax,ebx
jo bad_mask
mov [rdx],eax
jmp advance
.endif
bad_mask:
mov edi,2
mov eax,60
syscall
ordinary:
test r9d,r9d
jnz advance
inc r8
mov rax,r8
shr rax,32
jnz failed
mov r9d,1
jmp advance
space:
.ifdef WEIGHTED
cmp r9d,2
je bad_mask
cmp r9d,3
je bad_mask
.endif
xor r9d,r9d
advance:
check_buffer:
cmp rcx,rdi
jb next
jmp read_chunk
failed:
mov edi,1
mov eax,60
syscall
eof:
xor edi,edi
xor ecx,ecx
newline:
test r10d,r10d
jz done
invalid:
.ifdef WEIGHTED
jmp bad_mask
.endif
cmp r13d,65537
je bad_mask
mov dword ptr [r14+136],65536
# Drain the rest of a malformed line before processing the next line.
xor r8d,r8d
xor ebp,ebp
test rcx,rcx
jz done
cmp byte ptr [rsi+rcx-1],10
je done
drain:
cmp rcx,rdi
jb skip
xor eax,eax
xor edi,edi
mov edx,4096
syscall
cmp rax,-4
je drain
test rax,rax
js failed
mov rdi,rax
mov ecx,0
jz done
skip:
inc ecx
cmp byte ptr [rsi+rcx-1],10
jne drain
done:
.ifdef WEIGHTED
.ifndef COLUMNS
cmp r13d,65538
ja store
.endif
cmp r9d,2
je bad_mask
cmp r9d,3
je bad_mask
.ifndef COLUMNS
cmp r8,[rsp+4096+24]
jne bad_mask
store:
.endif
.endif
mov [r14+8],r8
cmp rbp,8
ja overflow
je saved
pad:
mov byte ptr [r14+rbp+72],255
inc ebp
cmp ebp,8
jb pad
jmp saved
overflow:
mov byte ptr [r14+72],254
saved:
add r14,8
dec r13w
jnz new_line
.ifdef COLUMNS
mov [rsi-16],rcx
mov [rsi-8],rdi
test r13d,131072
jz initial_done
pop r15
pop r14
pop r12
pop r8
ret
# Resume with the same UTF-8 decoder and refill path. Slot seven is
# scratch for one row. Preserve the arena and both loop registers.
resume:
push r8
push r12
push r14
push r15
lea rsi,[r14+BUFFER]
mov rcx,[rsi-16]
mov rdi,[rsi-8]
add r14,56
mov r13d,131073
jmp new_line
initial_done:
.else
add rsp,4096
.endif
