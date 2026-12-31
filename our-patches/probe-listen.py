# which second listeners Windows allows, and when a server can listen again
import socket, sys, subprocess, time
EX=getattr(socket,'SO_EXCLUSIVEADDRUSE',-5)
def mk(opt, port=0, host='127.0.0.1', fam=socket.AF_INET):
    s=socket.socket(fam)
    if fam==socket.AF_INET6: s.setsockopt(41,27,1)
    if 'r' in opt: s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
    if 'x' in opt: s.setsockopt(socket.SOL_SOCKET,EX,1)
    try: s.bind((host,port)); s.listen(5); return s
    except OSError as e: s.close(); return e.winerror or e.errno
def ok(s): return 'yes' if isinstance(s,socket.socket) else s
print('a second listener: first option, host -> second none / reuse / exclusive on 127.0.0.1 and 0.0.0.0')
for o in ('','r','x'):
    for h in ('127.0.0.1','0.0.0.0'):
        r=[]
        for h2 in ('127.0.0.1','0.0.0.0'):
            for o2 in ('','r','x'):
                a=mk(o,0,h); p=a.getsockname()[1]; b=mk(o2,p,h2); r.append((h2,o2 or '-',ok(b)))
                a.close(); isinstance(b,socket.socket) and b.close()
        print(o or '-',h,r)
print('listen again after closing the listener: state of an accepted connection')
def again(o,o2,how):
    n=[]
    for _ in range(5):
        l=mk(o); p=l.getsockname()[1]; c=socket.create_connection(('127.0.0.1',p)); s,_a=l.accept(); keep=[]
        if how=='open': keep=[c,s]
        elif how=='server closed first': s.close(); c.recv(1); c.close()
        elif how=='server closed, client open': s.close(); keep=[c]
        elif how=='client closed first': c.close(); s.recv(1); s.close()
        elif how=='client closed, server open': c.close(); keep=[s]
        l.close(); b=mk(o2,p); n.append(ok(b)); isinstance(b,socket.socket) and b.close()
        for k in keep: k.close()
    return n
for how in ('open','server closed first','server closed, client open','client closed first','client closed, server open'):
    for o in ('','r','x'): print(how,'|',o or '-',again(o,o,how), '| then with the other', again(o,'x' if o!='x' else '',how))
print('IPv4 and IPv6 wildcard with one port'); a=mk('x',0,'0.0.0.0'); print(ok(mk('x',a.getsockname()[1],'::',socket.AF_INET6)))
