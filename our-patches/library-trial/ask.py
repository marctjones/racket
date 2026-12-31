# What Windows does after SetDllDirectoryW(""): is it inherited, are dependencies covered, is PATH still searched?
import ctypes, os, subprocess, sys
k = ctypes.WinDLL("kernel32", use_last_error=True)
k.LoadLibraryExW.restype = ctypes.c_void_p
k.LoadLibraryExW.argtypes = [ctypes.c_wchar_p, ctypes.c_void_p, ctypes.c_uint32]
def load(name):  # as rktio does it
    return bool(k.LoadLibraryExW(name, None, 8))
def state():
    b = ctypes.create_unicode_buffer(600)
    k.SetLastError(0)
    return k.GetDllDirectoryW(600, b), b.value
if len(sys.argv) > 1:
    w = sys.argv[1]
    if w == "set": k.SetDllDirectoryW(""); w = sys.argv[2]
    print(w, load(w), state()); sys.exit()
me, base = os.path.abspath(__file__), os.getcwd()
def child(label, cwd, *args, env=None):
    r = subprocess.run([sys.executable, me, *args], cwd=cwd, env=env, capture_output=True, text=True)
    print(label, "->", (r.stdout + r.stderr).strip(), flush=True)
here = os.path.join(base, "here")        # has dep.dll
apart = os.path.join(base, "apart")      # has user.dll, which needs dep.dll
child("python's own state, bare name in the current directory", here, "dep.dll")
child("after the call, bare name in the current directory", here, "set", "dep.dll")
child("before, library elsewhere whose dependency is in the current directory", here, os.path.join(apart, "user.dll"))
child("after, the same", here, "set", os.path.join(apart, "user.dll"))
env = dict(os.environ, PATH=here + ";" + os.environ["PATH"])
child("after, bare name found through PATH", apart, "set", "dep.dll", env=env)
# a child of a process that made the call
k.SetDllDirectoryW(None)
r = subprocess.run([os.path.join(base, "plain.exe")], cwd=here, capture_output=True, text=True); print("child, parent has the default ->", r.stdout.strip())
k.SetDllDirectoryW("")
r = subprocess.run([os.path.join(base, "plain.exe")], cwd=here, capture_output=True, text=True); print("child, parent made the call ->", r.stdout.strip())
k.SetDllDirectoryW(apart)
r = subprocess.run([os.path.join(base, "plain.exe")], cwd=here, capture_output=True, text=True); print("child, parent set a folder ->", r.stdout.strip())
