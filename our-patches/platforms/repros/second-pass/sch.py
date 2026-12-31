# random arithmetic/data expressions, compiled module vs. interpreted eval vs. opaque args
import random,sys
random.seed(int(sys.argv[1]))
C=['0','1','-1','2','7','-0.0','0.0','1.5','+nan.0','+inf.0','1/2','4611686018427387903','1152921504606846975','-1152921504606846976','#f',"'()","'a",'"s"','#\\a','(expt 2 70)','1+2i']
U=['add1','sub1','zero?','abs','car','cdr','not','null?','pair?','exact->inexact','inexact->exact','bitwise-not','sqrt','magnitude','positive?','even?','list?','vector-length','string-length','unbox','fixnum?','round','truncate','box','list','integer-length','exact-integer?','char->integer','number->string']
B=['+','-','*','/','<','>','=','<=','max','min','quotient','remainder','modulo','eq?','eqv?','equal?','cons','bitwise-and','bitwise-ior','bitwise-xor','arithmetic-shift','list','append','memq','expt','bitwise-bit-set?']
def e(d,vs):
    r=random.random()
    if d==0 or r<.12: return random.choice(C+vs*6)
    if r<.35:return f"({random.choice(U)} {e(d-1,vs)})"
    if r<.7:
        op=random.choice(B)
        if op in('arithmetic-shift','expt','bitwise-bit-set?'): return f"({op} {e(d-1,vs)} {random.choice(['0','1','2','-1','-3','60','62'])})" if op!='expt' else f"(expt {e(d-1,vs)} {random.choice(['0','1','2','-1','0.0','1/2'])})"
        return f"({op} {e(d-1,vs)} {e(d-1,vs)})"
    if r<.78:return f"(if {e(d-1,vs)} {e(d-1,vs)} {e(d-1,vs)})"
    if r<.88:
        v=f"x{len(vs)}";return f"(let ([{v} {e(d-1,vs)}]) {e(d-1,vs+[v])})"
    if r<.94:
        v=f"x{len(vs)}";return f"((lambda ({v} [y{len(vs)} {e(d-1,vs)}]) {e(d-1,vs+[v])}) {e(d-1,vs)})"
    return f"(let-values ([(p q) (values {e(d-1,vs)} {e(d-1,vs)})]) {e(d-1,vs+['p','q'])})"
print("#lang racket/base\n(provide fs es)")
es=[e(4,['a','b']) for _ in range(1200)]
print("(define fs (list"); [print(f"(lambda (a b) {x})") for x in es]; print("))\n(define es '("); [print(x) for x in es]; print("))")
