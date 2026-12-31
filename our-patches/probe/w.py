import socket, select, ctypes, time, sys
from ctypes import wintypes as W
ws=ctypes.WinDLL('ws2_32',use_last_error=True); k=ctypes.WinDLL('kernel32')
class NE(ctypes.Structure): _fields_=[('l',ctypes.c_long),('c',ctypes.c_int*10)]
ws.WSAEventSelect.argtypes=[ctypes.c_size_t,ctypes.c_void_p,ctypes.c_long]; ws.WSACreateEvent.restype=ctypes.c_void_p; k.WaitForSingleObject.argtypes=[ctypes.c_void_p,ctypes.c_uint32]; k.ResetEvent.argtypes=[ctypes.c_void_p]; ws.WSAEnumNetworkEvents.argtypes=[ctypes.c_size_t,ctypes.c_void_p,ctypes.c_void_p]
FD_WRITE=2; FD_CONNECT=16; FD_CLOSE=32
def pair():
    l=socket.socket(); l.bind(('127.0.0.1',0)); l.listen(1); c=socket.create_connection(l.getsockname()); s,_=l.accept(); l.close(); c.setblocking(False); return c,s
def wr(c): return bool(select.select([],[c],[],0)[1])
for size in (1,100,4096,65536,1000000):
    c,s=pair(); n=0; b=b'x'*size
    try:
        while True: n+=c.send(b)
    except BlockingIOError: pass
    m=0
    try:
        while True: m+=c.send(b'x')
    except BlockingIOError: pass
    time.sleep(.2); r=[wr(c)]
    e=ws.WSACreateEvent(); out=[]
    for mask in (FD_WRITE,FD_WRITE|FD_CLOSE,FD_WRITE|FD_CONNECT,FD_CONNECT,FD_WRITE|FD_CONNECT|FD_CLOSE):
        for again in range(3):
            k.ResetEvent(e); ws.WSAEventSelect(c.fileno(),e,mask); w=k.WaitForSingleObject(e,100); x=NE(); ws.WSAEnumNetworkEvents(c.fileno(),None,ctypes.byref(x)); out.append((mask,'signal' if w==0 else 'quiet',x.l)); ws.WSAEventSelect(c.fileno(),None,0)
            c.setblocking(False)
            try: c.send(b'x'); out.append('SENT')
            except BlockingIOError: pass
    # does a wait end when the reader reads?
    k.ResetEvent(e); ws.WSAEventSelect(c.fileno(),e,FD_WRITE|FD_CLOSE); w0=k.WaitForSingleObject(e,0); s.settimeout(1); got=0
    t=time.time()
    try:
        while time.time()-t<1: got+=len(s.recv(1<<20))
    except socket.timeout: pass
    w1=k.WaitForSingleObject(e,1000)
    print(size,'sent',n,'+',m,'then select says writable',r,out,'before read',w0,'after reading',got,w1); c.close(); s.close()
print('--- as Racket does it: no WSAEnumNetworkEvents, a new event each time')
def rounds(c,mask,n=6):
    r=''
    for _ in range(n):
        e=ws.WSACreateEvent(); ws.WSAEventSelect(c.fileno(),e,mask); w=k.WaitForSingleObject(e,50); ws.WSAEventSelect(c.fileno(),None,0); ws.WSACloseEvent(ctypes.c_void_p(e)); c.setblocking(False); r+='S' if w==0 else '.'
    return r
for mask in (50,34,16,2,32):
    c,s=pair()
    try:
        while True: c.send(b'x'*4096)
    except BlockingIOError: pass
    time.sleep(.2); a=rounds(c,mask); b=rounds(c,34)
    # and it must still end when the reader reads
    e=ws.WSACreateEvent(); ws.WSAEventSelect(c.fileno(),e,34); w0=k.WaitForSingleObject(e,100); s.settimeout(.5); g=0
    try:
        while True: g+=len(s.recv(1<<20))
    except socket.timeout: pass
    print('mask',mask,a,'then mask 34',b,'| before reading',w0,'after',k.WaitForSingleObject(e,500)); c.close(); s.close()
