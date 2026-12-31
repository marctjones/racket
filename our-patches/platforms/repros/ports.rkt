#lang racket/base
;; ops on wrapped ports vs. a plain bytes port
(require racket/port)
(define shown (make-hash))
(define (report k . xs) (hash-update! shown k add1 0) (when (<= (hash-ref shown k) 2) (printf "~s: ~s\n" k xs)))
(define (pick l) (list-ref l (random (length l))))
(define (rb n) (apply bytes (build-list n (lambda (_) (pick '(97 98 10 13 206 187 255 32 240 159 152 128))))))
(define (wrap k b)
  (define n (bytes-length b))
  (case k
    [(limited) (make-limited-input-port (open-input-bytes (bytes-append b #"XYZ")) n)]
    [(append) (let ([i (random (add1 n))]) (input-port-append #t (open-input-bytes (subbytes b 0 i)) (open-input-bytes (subbytes b i))))]
    [(peeking) (peeking-input-port (open-input-bytes b))]
    [(peeking-skip) (peeking-input-port (open-input-bytes (bytes-append #"QQQ" b)) 'x 3)]
    [(dup) (dup-input-port (open-input-bytes b) #t)]
    [(pipe) (let-values ([(i o) (make-pipe)]) (write-bytes b o) (close-output-port o) i)]
    [(specials) (let-values ([(i o) (make-pipe-with-specials)]) (write-bytes b o) (close-output-port o) i)]
    [(reloc) (relocate-input-port (open-input-bytes b) 1 0 1)]
    [(r2p) (let ([p (open-input-bytes b)]) (make-input-port/read-to-peek 'x (lambda (s) (let ([r (read-bytes-avail!* s p)]) (if (eqv? r 0) p r))) #f void))]
    [(reencode) (reencode-input-port (open-input-bytes b) "latin1")]
    [(filter) (filter-read-input-port (open-input-bytes b) (lambda (s r) r) (lambda (s r) r))]))
(define (op->thunk)
  (define k (random 8)) (define s (random 6)) (define m (add1 (random 6))) (define md (pick '(linefeed return return-linefeed any any-one)))
  (case k [(0) (cons 'rb (lambda (p) (read-bytes m p)))] [(1) (cons (list 'pb m s) (lambda (p) (peek-bytes m s p)))]
    [(2) (cons (list 'line md) (lambda (p) (read-bytes-line p md)))] [(3) (cons 'char (lambda (p) (read-char p)))] [(4) (cons 'pchar (lambda (p) (peek-char p s)))]
    [(5) (cons 'rs (lambda (p) (read-string m p)))] [(6) (cons 'rx (lambda (p) (regexp-try-match (pick* m) p)))] [(7) (cons 'pos (lambda (p) (let ([x (file-position p)]) x)))]))
(define rxs (vector #rx#"^a" #rx#"b+" #rx#"[\n\r]+" #rx#"\316\273" #rx#"^.?$" #rx#"a.*b"))
(define (pick* m) (vector-ref rxs (sub1 m)))
(define t0 (current-inexact-milliseconds)) (define cnt 0)
(define kinds '(limited append peeking peeking-skip dup pipe specials reloc r2p filter))
(let loop () (when (< (- (current-inexact-milliseconds) t0) 25000)
  (set! cnt (add1 cnt))
  (define b (rb (random 14))) (define k (pick kinds)) (define lines? (zero? (random 2)))
  (define p (open-input-bytes b)) (define q (wrap k b))
  (when lines? (port-count-lines! p) (port-count-lines! q))
  (define ops (build-list (add1 (random 6)) (lambda (_) (op->thunk))))
  (let/ec esc (for ([o ops] [i (in-naturals)])
    (define (run f p) (with-handlers ([exn:fail? exn-message]) (define v (or (sync/timeout 5 (let ([c (make-channel)] ) (thread (lambda () (channel-put c (list (with-handlers ([exn:fail? exn-message]) (f p)))))) c)) 'HANG)) (list v (and lines? (call-with-values (lambda () (port-next-location p)) list)))))
    (define x (run (cdr o) p)) (define y (run (cdr o) q))
    (unless (equal? x y) (report (list k lines? (if (pair? (car o)) (caar o) (car o))) b (map car ops) i x y) (esc 0))))
  (loop)))
(printf "~a ~s\n" cnt shown)
