import random,re,sys,json,signal
random.seed(int(sys.argv[1])); N=int(sys.argv[2])
def atom(d,g):
    r=random.random()
    if d<=0 or r<.5: return random.choice(['a','b','c','A','.','[ab]','[^a]','[a-c]','\n',r'\w',r'\W',r'\b',r'\B','^','$','ab','abc','[^b\n]',r'\s'])
    k=random.random()
    if k<.35:
        g[0]+=1; return '('+alt(d-1,g)+')'
    if k<.5: return '(?:'+alt(d-1,g)+')'
    if k<.6: return '(?='+alt(d-1,g)+')'
    if k<.7: return '(?!'+alt(d-1,g)+')'
    if k<.78: return '(?<='+alt(d-1,g)+')'
    if k<.86: return '(?<!'+alt(d-1,g)+')'
    if k<.91: return '(?i:'+alt(d-1,g)+')'
    if k<.95: return '(?>'+alt(d-1,g)+')'
    if g[0]: return '\\%d'%random.randint(1,g[0])
    return 'b'
def piece(d,g):
    a=atom(d,g)
    if a in('^','\\Z',r'\b',r'\B') or a.startswith(('(?=','(?!','(?<')): return a
    if len(a)>1 and a[0] not in '([\\': a='(?:'+a+')'
    return a+random.choice(['','','','','*','+','?','*?','+?','??','{2}','{1,2}','{0,2}?','{2,}'])
def seq(d,g): return ''.join(piece(d,g) for _ in range(random.randint(1,3)))
def alt(d,g): return '|'.join(seq(d,g) for _ in range(random.choice([1,1,1,2,2,3])))
n=0
class TO(Exception): pass
def h(*a): raise TO()
signal.signal(signal.SIGALRM,h)
while n<N:
    p=alt(3,[0])
    try: r=re.compile(p.encode(),re.S)
    except Exception: continue
    ss=[''.join(random.choice('aabbcABC \n') for _ in range(random.randint(0,10))) for _ in range(4)]
    out=[]
    try:
        signal.setitimer(signal.ITIMER_REAL,.5)
        for s in ss:
            m=r.search(s.encode()); off=random.randint(0,len(s))
            out.append([s,None if m is None else [list(m.span(i)) for i in range(r.groups+1)]])
        signal.setitimer(signal.ITIMER_REAL,0)
    except TO: continue
    print(json.dumps([p.replace("\\Z","$"),out])); n+=1
