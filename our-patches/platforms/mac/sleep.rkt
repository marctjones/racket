#lang racket/base
;; how long short sleeps take, beside Python's
(require racket/system racket/list racket/string "../p.rkt")
(define (ms) (current-inexact-monotonic-milliseconds))
(define (show label f) (printf "~a:" label) (for ([n '(1 5 10 20 50)]) (define l (sort (for/list ([_ 40]) (define t (ms)) (f (/ n 1000.0)) (- (ms) t)) <)) (printf "  ~a ms -> ~a, worst ~a" n (/ (round (* 10 (list-ref l 20))) 10) (/ (round (* 10 (last l))) 10))) (newline) (flush-output))
(define py "import time,select,sys\ndef show(label,f):\n  o=label+':'\n  for n in (1,5,10,20,50):\n    l=[]\n    for _ in range(40):\n      t=time.monotonic(); f(n/1000); l.append((time.monotonic()-t)*1000)\n    l.sort(); o+='  %d ms -> %.1f, worst %.1f'%(n,l[20],l[-1])\n  print(o,flush=True)\nshow('python time.sleep',time.sleep)\nshow('python select',lambda s: select.select([],[],[],s))\nif hasattr(select,'kqueue'):\n  k=select.kqueue(); show('python kqueue',lambda s:k.control([],1,s))\nif hasattr(select,'poll'):\n  p=select.poll(); show('python poll',lambda s:p.poll(int(s*1000)))\n")
(for ([_ 2]) (show "racket sleep" sleep) (show "racket sync/timeout" (lambda (s) (sync/timeout s never-evt))) (system* python "-c" py))
