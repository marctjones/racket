import random,json,sys
random.seed(int(sys.argv[1]))
for _ in range(60000):
    k=random.random(); s=''.join(random.choice('0123456789') for _ in range(random.choice([1,2,5,17,20,40,60])))
    if k<.8:
        i=random.randint(0,len(s)); s=(s[:i] or '0')+'.'+(s[i:] or '0')
        if random.random()<.6: s+='e'+random.choice(['','-','+'])+str(random.choice([0,1,5,20,29,30,31,100,290,300,307,308,309,320,323,324,325,340,400,99999,10**20]))
        if random.random()<.3: s='-'+s
        print(json.dumps([s,float(s).hex()]))
    else:
        s=''.join(random.choice('123456789') for _ in range(random.choice([30,31,32,60,100,300]))); print(json.dumps([s,str(int(s))]))
