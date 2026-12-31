# frame-png.py <raw 800x340 BGRA>: prints it as a PNG in base64, since a session can read a run's log but not its files.
import base64, struct, sys, zlib
d = open(sys.argv[1], 'rb').read(); w, h = 800, 340
rows = b''.join(b'\0' + b''.join(bytes((d[i+2], d[i+1], d[i])) for i in range(y*w*4, (y+1)*w*4, 4)) for y in range(h))
def part(t, b): return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
png = b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + part(b'IDAT', zlib.compress(rows, 9)) + part(b'IEND', b'')
print('FRAME ' + base64.b64encode(png).decode())
