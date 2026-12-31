#lang racket/base
;; random treelist ops against a list model
(require racket/treelist racket/list)
(define seed (string->number (vector-ref (current-command-line-arguments) 0)))
(random-seed seed)
(define seen (make-hash))
(define end (+ (current-inexact-milliseconds) 40000))
(define ctr 0)
(define (fresh) (set! ctr (add1 ctr)) ctr)
(define (mk n) (define l (for/list ([i n]) (fresh))) l)
(define (rsize) (case (random 5) [(0) (random 5)] [(1) (random 40)] [(2) (random 200)] [(3) (random 1200)] [else (random 3500)]))
(let outer ()
  (when (< (current-inexact-milliseconds) end)
    (let* ([l0 (mk (rsize))])
      (let loop ([n 12] [l l0] [t (list->treelist l0)] [ops '()] [prev l0] [pt (list->treelist l0)])
        (unless (zero? n)
          (define len (length l))
          (define op (list-ref '(take drop append prepend insert delete add cons sublist self set rev) (random 12)))
          (define i (random (add1 len)))
          (define-values (l2 t2 rec)
            (with-handlers ([exn:fail? (λ (e) (values #f #f (list op i 'EXN (exn-message e))))])
            (case op
              [(take) (values (take l i) (treelist-take t i) (list op i))]
              [(drop) (values (drop l i) (treelist-drop t i) (list op i))]
              [(append) (define x (mk (rsize))) (values (append l x) (treelist-append t (list->treelist x)) (list op (length x)))]
              [(prepend) (define x (mk (rsize))) (values (append x l) (treelist-append (list->treelist x) t) (list op (length x)))]
              [(self) (values (append l prev) (treelist-append t pt) (list op))]
              [(insert) (values (append (take l i) (list 'x) (drop l i)) (treelist-insert t i 'x) (list op i))]
              [(delete) (if (= i len) (values l t '(nop)) (values (append (take l i) (drop l (add1 i))) (treelist-delete t i) (list op i)))]
              [(set) (if (= i len) (values l t '(nop)) (values (append (take l i) (list 'y) (drop l (add1 i))) (treelist-set t i 'y) (list op i)))]
              [(add) (define x (mk (random 70))) (values (append l x) (for/fold ([t t]) ([e x]) (treelist-add t e)) (list op (length x)))]
              [(cons) (define x (mk (random 70))) (values (append (reverse x) l) (for/fold ([t t]) ([e x]) (treelist-cons t e)) (list op (length x)))]
              [(rev) (values (reverse l) (treelist-reverse t) (list op))]
              [(sublist) (define j (+ i (random (add1 (- len i))))) (values (take (drop l i) (- j i)) (treelist-sublist t i j) (list op i j))])))
          (define ops2 (cons rec ops))
          (define bad
            (with-handlers ([exn:fail? (λ (e) (cons 'EXN (exn-message e)))])
              (cond [(not t2) (list 'opexn rec)]
                    [(not (= (treelist-length t2) (length l2))) 'length]
                    [(not (equal? (treelist->list t2) l2)) 'iter]
                    [(not (for/and ([e l2] [k (in-naturals)]) (equal? (treelist-ref t2 k) e))) 'ref]
                    [(not (equal? t2 (list->treelist l2))) 'equal]
                    [else #f])))
          (if bad
              (let ([key (cons (if (pair? bad) (car bad) bad) (car rec))])
                (hash-update! seen key add1 0)
                (when (= 1 (hash-ref seen key)) (printf "~s\n   init ~a ops ~s\n" bad (length l0) (reverse ops2))))
              (loop (sub1 n) l2 t2 ops2 l t)))))
    (outer)))
(printf "~s\n" seen)
