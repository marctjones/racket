# issue 48: which ways to replace a file leave a moment without it, and which fail while others look at it or have it open?
import ctypes, os, subprocess, sys, tempfile, time
from ctypes import wintypes as W
k = ctypes.WinDLL("kernel32", use_last_error=True)
k.CreateFileW.restype = W.HANDLE
k.CreateFileW.argtypes = [W.LPCWSTR, W.DWORD, W.DWORD, W.LPVOID, W.DWORD, W.DWORD, W.HANDLE]
k.CloseHandle.argtypes = [W.HANDLE]
k.MoveFileExW.argtypes = [W.LPCWSTR, W.LPCWSTR, W.DWORD]
k.SetFileInformationByHandle.argtypes = [W.HANDLE, ctypes.c_int, W.LPVOID, W.DWORD]
k.GetFileAttributesW.restype = W.DWORD
BAD = W.HANDLE(-1).value
def opn(p, access=0, share=7): return k.CreateFileW(p, access, share, None, 3, 0x02000000, None)
def watch(p, how, stop):
    n = miss = 0; errs = {}
    while not os.path.exists(stop):
        for _ in range(200):
            n += 1
            if how == "attributes": ok = k.GetFileAttributesW(p) != 0xFFFFFFFF
            else:
                h = opn(p, 0x80000000 if how == "read" else 0); ok = h != BAD
                e = ctypes.get_last_error()
                if ok: k.CloseHandle(h)
            if not ok:
                e = ctypes.get_last_error(); miss += e in (2, 3); errs[e] = errs.get(e, 0) + 1
    print("looked", n, "missing", miss, "errors", errs)
def move(a, b):
    if k.MoveFileExW(a, b, 3): return 0
    return ctypes.get_last_error()
def posix(a, b):
    h = opn(a, 0x00110000)
    if h == BAD: return ("open", ctypes.get_last_error())
    name = b.encode("utf-16-le")
    class I(ctypes.Structure): _fields_ = [("flags", W.DWORD), ("root", W.HANDLE), ("len", W.DWORD), ("name", ctypes.c_byte * (len(name) + 2))]
    i = I(); i.flags = 3; i.len = len(name); ctypes.memmove(i.name, name, len(name))
    r = k.SetFileInformationByHandle(h, 22, ctypes.byref(i), ctypes.sizeof(i)); e = ctypes.get_last_error()
    k.CloseHandle(h); return 0 if r else e
def retry(a, b):
    for t in range(20):
        e = move(a, b)
        if not e: return 0
        time.sleep(0.001)
    return e
if len(sys.argv) > 1: watch(*sys.argv[1:]); sys.exit()
d = tempfile.mkdtemp()
for name, f in (("MoveFileEx", move), ("MoveFileEx, tried 20 times", retry), ("posix rename", posix)):
    for how in ("attributes", "open", "read"):
        p = os.path.join(d, "f"); open(p, "w").write("0")
        stop = os.path.join(d, "stop")
        w = subprocess.Popen([sys.executable, __file__, p, how, stop], stdout=subprocess.PIPE, text=True)
        time.sleep(0.5); bad = {}; t0 = time.time()
        for i in range(1000):
            q = os.path.join(d, "t"); open(q, "w").write(str(i))
            e = f(q, p)
            if e: bad[e] = bad.get(e, 0) + 1
        t = time.time() - t0; open(stop, "w").close(); out = w.communicate()[0].strip(); os.remove(stop)
        print(f"{name}; watcher uses {how}: failures of 1000 {bad}, {t:.2f} s; watcher {out}", flush=True)
    p = os.path.join(d, "g"); open(p, "w").write("0"); h = opn(p, 0x80000000); q = os.path.join(d, "t"); open(q, "w").write("1")
    print(f"{name}; file held open by a reader that shares: {f(q, p)}")
    k.CloseHandle(h); open(p, "w").write("0"); open(q, "w").write("1"); h = opn(p, 0x80000000, 3)
    print(f"{name}; held open without sharing delete: {f(q, p)}"); k.CloseHandle(h)
