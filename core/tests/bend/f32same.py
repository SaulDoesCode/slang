# f32same.py a b: the two outputs are the same but for numbers that differ by no more than F32
# arithmetic does: within 2^-20 of the larger of the two and 1, the precision Bend's numbers have
import re, sys
num = re.compile(r'-?\d+(?:\.\d+)?(?:e[-+]?\d+)?')
a, b = (open(p).read() for p in sys.argv[1:3])
if num.sub('#', a) != num.sub('#', b):
    sys.exit(1)
for x, y in zip(num.findall(a), num.findall(b)):
    x, y = float(x), float(y)
    if abs(x - y) > max(abs(x), abs(y), 1.0) * 2 ** -20:
        sys.exit(1)
sys.exit(0)
