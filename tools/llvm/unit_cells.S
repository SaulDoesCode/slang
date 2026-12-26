# Continuation of the Slang stride selector. eax is the printed stride.
# rsp points at the fields.S frame. The third line has 1..32768 bits.
.intel_syntax noprefix
.text
mov r12d, 1
test eax,eax
cmovz r12d,[rsp+144]
mov r8,[rsp+24]
lea r9,[rsp+208]
# Each line has six bytes. Leave room for the stride and decimal scratch.
.ifdef WEIGHTED
# 18 bytes per pair at the maximum state count.
sub rsp,589824
.endif
sub rsp,196624
mov rdi,rsp
mov word ptr [rdi],0x200a
add rdi,2
mov ecx,10
lea rsi,[rsp+16]
digits:
xor edx,edx
div ecx
add dl,48
dec rsi
mov [rsi],dl
test eax,eax
jnz digits
lea rcx,[rsp+16]
sub rcx,rsi
rep movsb
lea r10,[rip+hex]
xor ecx,ecx
xor r11d,r11d
cell:
mov word ptr [rdi],0x200a
add rdi,2
movzx eax,byte ptr [r9+rcx]
shl eax,15
or eax,r11d
# Little endian, high nibble first within each byte.
ror ax,8
mov edx,4
nibble:
rol ax,4
mov ebx,eax
and ebx,15
mov bl,[r10+rbx]
mov [rdi],bl
inc rdi
dec edx
jnz nibble
add r11d,r12d
inc ecx
cmp rcx,r8
jb cell
.ifdef WEIGHTED
lea rsi,[r9+32768]
pair:
mov word ptr [rdi],0x200a
add rdi,2
mov ecx,8
octet:
movzx eax,byte ptr [rsi]
inc rsi
mov edx,eax
shr eax,4
and edx,15
mov al,[r10+rax]
mov dl,[r10+rdx]
mov [rdi],al
mov [rdi+1],dl
add rdi,2
dec ecx
jnz octet
dec r8
jnz pair
.endif
mov rdx,rdi
mov rsi,rsp
sub rdx,rsi
mov edi,1
send:
mov eax,1
syscall
cmp rax,-4
je send
test rax,rax
jle failed
add rsi,rax
sub rdx,rax
jnz send
xor edi,edi
jmp finish
failed:
mov edi,1
finish:
mov eax,60
syscall
hex:
.ascii "0123456789abcdef"
