import ctypes as c
o=c.windll.oleaut32
o.SysAllocStringLen.restype=c.c_void_p; o.SysAllocStringLen.argtypes=[c.c_wchar_p,c.c_uint]; o.SysFreeString.argtypes=[c.c_void_p]
for n in (4,40,400,40000):
    p=o.SysAllocStringLen("a"*n,n); o.SysFreeString(p); o.SysFreeString(p)
    q=[o.SysAllocStringLen("b"*n,n) for _ in range(6)]
    print(n, "same memory given twice:", len(set(q))<len(q), flush=True)
