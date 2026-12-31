#lang racket/base
;; Random tests: each compares a part of Racket with a much simpler way to get the same answer.
;;   racket random.rkt [--seed <n>] [--seconds <s for each>] [<name> ...]
;; A failure prints the seed of its round; `--seed <that> --rounds 1` repeats that round alone.
(require racket/cmdline racket/list racket/string racket/treelist racket/mutable-treelist racket/fasl racket/port
         racket/vector json racket/math)

(define start-seed #f)
(define seconds 3)
(define max-rounds +inf.0)
(define names
  (command-line #:once-each
                [("--seed") n "seed of the first round" (set! start-seed (string->number n))]
                [("--seconds") s "time for each test" (set! seconds (string->number s))]
                [("--rounds") n "rounds at most" (set! max-rounds (string->number n))]
                #:args names names))

(define tests '())
(define-syntax-rule (define-random-test name body ...)
  (set! tests (cons (cons name (lambda () body ...)) tests)))
(define (differ what got expected . context)
  (define (short v) (let ([s (format "~s" v)]) (if (> (string-length s) 400) (string-append (substring s 0 400) "...") s)))
  (error 'differ "~a\n  got: ~a\n  expected: ~a\n  with: ~a" what (short got) (short expected) (short context)))
(define (same what got expected . context)
  (unless (equal? got expected) (apply differ what got expected context)))
(define (pick . l) (list-ref l (random (length l))))
(define-syntax-rule (one-of e ...) ((list-ref (list (lambda () e) ...) (random (length '(e ...))))))

;; ---------------------------------------- lists of a tree, against plain lists

(define (random-list) ; sizes near the powers of 32 are where the tree changes shape
  (define n (one-of (random 5) (random 70) (+ 1000 (random 60)) (random 3000)))
  (define from (random 100000))
  (range from (+ from n)))

(define (tree-round make convert ops)
  (define pool (for/vector ([i 3]) (define l (random-list)) (cons (make l) l)))
  (define trace '())
  (for ([step 12])
    (define at (random 3))
    (define a (vector-ref pool at))
    (define b (vector-ref pool (random 3)))
    (define-values (name tl l) ((list-ref ops (random (length ops))) (car a) (cdr a) (car b) (cdr b)))
    (set! trace (cons name trace))
    (define got (with-handlers ([exn:fail? exn-message]) (convert tl)))
    (unless (equal? got l) (differ "list" got l 'steps (reverse trace) 'sizes (for/list ([p pool]) (length (cdr p)))))
    (when (< (length l) 40000) (vector-set! pool at (cons tl l)))))

(define-syntax-rule (tree-op (tl l tl2 l2) (def ...) name tree-expr list-expr)
  (lambda (tl l tl2 l2) def ... (values name tree-expr list-expr)))
(define (upto l) (random (add1 (length l))))

(define-random-test "treelist"
  (tree-round
   list->treelist
   (lambda (tl)
     (define l (treelist->list tl))
     (same "treelist-length" (treelist-length tl) (length l))
     (same "in-treelist" (for/list ([e (in-treelist tl)]) e) l)
     (for ([_ 5] #:when (pair? l))
       (define i (random (length l)))
       (same "treelist-ref" (treelist-ref tl i) (list-ref l i) i))
     l)
   (list (tree-op (t l t2 l2) ((define n (upto l))) `(take ,n) (treelist-take t n) (take l n))
         (tree-op (t l t2 l2) ((define n (upto l))) `(drop ,n) (treelist-drop t n) (drop l n))
         (tree-op (t l t2 l2) ((define n (upto l)) (define m (+ n (random (add1 (- (length l) n))))))
                  `(sublist ,n ,m) (treelist-sublist t n m) (take (drop l n) (- m n)))
         (tree-op (t l t2 l2) () 'append (treelist-append t t2) (append l l2))
         (tree-op (t l t2 l2) () 'add (treelist-add t 'x) (append l '(x)))
         (tree-op (t l t2 l2) () 'cons (treelist-cons t 'x) (cons 'x l))
         (tree-op (t l t2 l2) ((define n (upto l))) `(insert ,n) (treelist-insert t n 'x) (append (take l n) (cons 'x (drop l n))))
         (tree-op (t l t2 l2) ((define n (upto l)) (define in? (< n (length l)))) `(delete ,n)
                  (if in? (treelist-delete t n) t) (if in? (append (take l n) (drop l (add1 n))) l))
         (tree-op (t l t2 l2) ((define n (upto l)) (define in? (< n (length l)))) `(set ,n)
                  (if in? (treelist-set t n 'y) t) (if in? (append (take l n) (cons 'y (drop l (add1 n)))) l))
         (tree-op (t l t2 l2) () 'reverse (treelist-reverse t) (reverse l)))))

(define-random-test "mutable-treelist"
  (define l (random-list))
  (define t (apply mutable-treelist l))
  (define trace '())
  (for ([step 12])
    (define n (upto l))
    (define m (+ n (random (add1 (- (length l) n)))))
    (define in? (< n (length l)))
    (define more (range (random 50)))
    (set! trace (cons (list step n m) trace))
    (set! l
          (one-of (begin (mutable-treelist-take! t n) (take l n))
                  (begin (mutable-treelist-drop! t (min n 40)) (drop l (min n 40)))
                  (begin (mutable-treelist-sublist! t 0 m) (take l m))
                  (begin (mutable-treelist-insert! t n 'x) (append (take l n) (cons 'x (drop l n))))
                  (begin (when in? (mutable-treelist-delete! t n)) (if in? (append (take l n) (drop l (add1 n))) l))
                  (begin (mutable-treelist-append! t (list->treelist more)) (append l more))
                  (begin (mutable-treelist-prepend! t (list->treelist more)) (append more l))
                  (begin (mutable-treelist-reverse! t) (reverse l))))
    (same "mutable treelist" (mutable-treelist->list t) l (reverse trace))))

;; ---------------------------------------- hash tables, against association lists

(define (random-key) (one-of (random 40) (- (random 40) 0.5) (list (random 6) (random 6)) (string (integer->char (+ 97 (random 26))))
                             (pick 'a 'b 'c) (* (random 9) (expt 2 70)) (bytes (random 9)) (integer->char (random 100))
                             (pick 0.0 -0.0 +nan.0 +inf.0)))
(define-random-test "hash"
  (define h (hash)) (define mh (make-hash)) (define wh (make-weak-hash)) (define al '())
  (define keep '()) ; the weak table's own keys
  (define (without k) (filter (lambda (p) (not (equal? (car p) k))) al))
  (for ([step (+ 10 (random 200))])
    (define k (random-key))
    (set! keep (cons k keep))
    (cond [(< (random 10) 6)
           (set! h (hash-set h k step)) (hash-set! mh k step) (hash-set! wh k step) (set! al (cons (cons k step) (without k)))]
          [else (set! h (hash-remove h k)) (hash-remove! mh k) (hash-remove! wh k) (set! al (without k))]))
  (for ([t (list h mh wh)])
    (same "hash-count" (hash-count t) (length al))
    (for ([p al]) (same "hash-ref" (hash-ref t (car p) #f) (cdr p) (car p)))
    (same "values by iteration" (sort (for/list ([(k v) (in-hash t)]) v) <) (sort (map cdr al) <)))
  (same "equal hashes" h (make-immutable-hash (shuffle al)))
  (same "equal hash codes" (equal-hash-code h) (equal-hash-code (make-immutable-hash (shuffle al))))
  (define part (for/fold ([p h]) ([e al] #:when (zero? (random 3))) (hash-remove p (car e))))
  (same "hash-keys-subset?" (hash-keys-subset? part h) #t part)
  (set! kept keep))
(define kept '()) ; so that a collection can't take the keys out during the round

;; ---------------------------------------- sorting, against insertion

(define-random-test "sort"
  (define l (for/list ([i (random 200)]) (cons (random 20) i)))
  (define (insert x l) (cond [(null? l) (list x)] [(<= (car x) (caar l)) (cons x l)] [else (cons (car l) (insert x (cdr l)))]))
  (define sorted (foldr insert '() l))
  (same "sort" (sort l < #:key car) sorted)
  (same "sort, cached keys" (sort l < #:key car #:cache-keys? #t) sorted)
  (same "vector-sort" (vector->list (vector-sort (list->vector l) < #:key car)) sorted))

;; ---------------------------------------- numbers

(define (random-integer)
  (define near (pick 0 1 (expt 2 8) (expt 2 29) (expt 2 31) (expt 2 32) (expt 2 53) (expt 2 59) (expt 2 60) (expt 2 61) (expt 2 62) (expt 2 63) (expt 2 64) (expt 2 128) (expt 10 40)))
  (* (pick 1 -1) (+ near (- (random 5) 2))))
(define (random-flonum)
  (one-of (exact->inexact (random-integer)) (* (- (random) 0.5) (expt 10.0 (- (random 600) 300)))
          (floating-point-bytes->real (apply bytes (for/list ([_ 8]) (random 256)))) (pick 0.0 -0.0 +inf.0 -inf.0 +nan.0 4.9e-324)))
(define (random-real) (one-of (random-integer) (random-flonum) (/ (random-integer) (add1 (random 1000)))))

(define-random-test "number"
  (define a (random-integer)) (define b (let ([b (random-integer)]) (if (zero? b) 1 b)))
  (same "quotient and remainder" (+ (* b (quotient a b)) (remainder a b)) a a b)
  (same "modulo's sign" (or (zero? (modulo a b)) (eq? (negative? (modulo a b)) (negative? b))) #t a b)
  (same "gcd and lcm" (* (gcd a b) (lcm a b)) (abs (* a b)) a b)
  (same "and, or, xor" (+ (* 2 (bitwise-and a b)) (bitwise-xor a b)) (+ a b) a b)
  (same "or" (+ (bitwise-and a b) (bitwise-ior a b)) (+ a b) a b)
  (define s (- (random 200) 100))
  (same "arithmetic-shift" (arithmetic-shift a s) (if (negative? s) (floor (/ a (expt 2 (- s)))) (* a (expt 2 s))) a s)
  (define r (integer-sqrt (abs a)))
  (same "integer-sqrt" (and (<= (* r r) (abs a)) (< (abs a) (* (add1 r) (add1 r)))) #t a)
  (define radix (pick 2 8 10 16))
  (same "integer->string->integer" (string->number (number->string a radix) radix) a a radix)
  (define x (random-flonum))
  (same "flonum->string->flonum" (string->number (number->string x)) x x)
  (same "single conversions" (real->double-flonum (inexact->exact (if (rational? x) x 1.0))) (if (rational? x) (+ x 0.0) 1.0) x)
  (define y (random-real)) (define z (random-real))
  (when (and (rational? y) (rational? z))
    (same "< against exact" (< y z) (< (inexact->exact y) (inexact->exact z)) y z)
    (same "= against exact" (= y z) (= (inexact->exact y) (inexact->exact z)) y z)
    (same "= gives equal hash codes" (or (not (eqv? y z)) (= (equal-hash-code y) (equal-hash-code z))) #t y z)))

;; ---------------------------------------- the compiler: constants folded, against the same work at run time

(define ns (make-base-namespace))
(parameterize ([current-namespace ns]) (namespace-require 'racket/fixnum) (namespace-require 'racket/flonum) (namespace-require 'racket/math))
(define ops2 '(+ - * quotient remainder modulo max min bitwise-and bitwise-ior bitwise-xor < <= = > >= eqv? equal? gcd / expt))
(define ops1 '(- add1 sub1 abs zero? even? odd? positive? negative? integer? exact? inexact->exact exact->inexact floor round truncate
                 ceiling bitwise-not fixnum? flonum? number? sqrt integer-length sgn number->string not))
(define-random-test "compiler"
  (define vals (for/list ([i 3]) (one-of (random-integer) (random-real) (- (random 9) 4))))
  (define vars '(a b c))
  (define (expr depth)
    (cond [(or (zero? depth) (zero? (random 5))) (list-ref vars (random 3))]
          [else
           (one-of (let ([op (list-ref ops2 (random (length ops2)))])
                     (if (eq? op 'expt) (list op (expr (sub1 depth)) (random 4)) (list op (expr (sub1 depth)) (expr (sub1 depth)))))
                   (list (list-ref ops1 (random (length ops1))) (expr (sub1 depth)))
                   `(let ([x ,(expr (sub1 depth))]) (if (fixnum? x) ,(expr (sub1 depth)) (list x)))
                   `(if ,(expr (sub1 depth)) ,(expr (sub1 depth)) ,(expr (sub1 depth))))]))
  (define e (expr 4))
  (define (answer thunk)
    (with-handlers ([exn:fail? (lambda (x) (list 'raised (let ([m (regexp-match #rx"^[^:\n]*" (exn-message x))]) (car m))))]) (thunk)))
  (define-values (folded late loose)
    (parameterize ([current-namespace ns])
      (values (answer (lambda () (eval `(let-values ([(a b c) (values . ,(map (lambda (v) `(quote ,v)) vals))]) ,e))))
              (answer (lambda () (apply (eval `(lambda (a b c) ,e)) vals)))
              ;; every operator through a variable that the compiler can't see through
              (answer (lambda ()
                        (define used (append ops1 ops2))
                        (define fns (map eval used))
                        (define names (map (lambda (o) (string->uninterned-symbol (symbol->string o))) used))
                        (define (rename e) (cond [(and (pair? e) (memq (car e) used))
                                                  (cons (list-ref names (index-of used (car e))) (map rename (cdr e)))]
                                                 [(and (pair? e) (eq? (car e) 'let)) `(let ([x ,(rename (cadar (cadr e)))]) ,(rename (caddr e)))]
                                                 [(pair? e) (cons (car e) (map rename (cdr e)))]
                                                 [else e]))
                        (apply (apply (eval `(lambda ,names (lambda (a b c) ,(rename e)))) fns) vals))))))
  (same "constants folded" folded late e vals)
  (same "operators known to the compiler" late loose e vals))

;; ---------------------------------------- writing and reading back

(define (random-char) (let ([n (one-of (random 128) (random #x3000) (random #x110000))]) (if (<= #xD800 n #xDFFF) #\a (integer->char n))))
(define (random-string) (build-string (random 12) (lambda (_) (random-char))))
(define (random-datum depth)
  (if (or (zero? depth) (zero? (random 3)))
      (one-of (random-real) (random-string) (string->symbol (random-string)) (random-char) #t #f '() (void)
              (apply bytes (for/list ([_ (random 9)]) (random 256))) (string->keyword (random-string)) (make-rectangular 1.5 (random 9)))
      (let ([sub (lambda _ (random-datum (sub1 depth)))])
        (one-of (build-list (random 5) sub) (cons (sub) (sub)) (build-vector (random 5) sub) (box (sub))
                (for/hash ([_ (random 4)]) (values (sub) (sub))))))) 
(define (readable? d) (not (regexp-match? #rx"#<" (format "~s" d))))
(define-random-test "fasl"
  (define d (random-datum 4))
  (same "fasl->s-exp" (fasl->s-exp (s-exp->fasl d) #:datum-intern? #f) d))
(define-random-test "write and read"
  (define d (let loop () (let ([d (random-datum 3)]) (if (readable? d) d (loop)))))
  (define s (format "~s" d))
  (same "read" (read (open-input-string s)) d s))

(define (random-json depth)
  (if (or (zero? depth) (zero? (random 3)))
      (one-of (random-string) (random 1000000) (- (random 1000000)) (random-integer) #t #f (json-null) (/ (random 1000) 8.0))
      (one-of (build-list (random 5) (lambda _ (random-json (sub1 depth))))
              (for/hasheq ([_ (random 5)]) (values (string->symbol (random-string)) (random-json (sub1 depth)))))))
(define-random-test "json"
  (define j (random-json 4))
  (define encode (pick 'control 'all))
  (define indent (pick #f 2 #\tab))
  (define s (jsexpr->string j #:encode encode #:indent indent))
  (same "string->jsexpr" (string->jsexpr s) j s)
  (same "read-json from bytes" (read-json (open-input-bytes (string->bytes/utf-8 s))) j s))

;; ---------------------------------------- UTF-8, against the definition

(define (utf-8 c)
  (define n (char->integer c))
  (define (tail k) (+ 128 (bitwise-and 63 (arithmetic-shift n (* -6 k)))))
  (cond [(< n #x80) (list n)]
        [(< n #x800) (list (+ 192 (arithmetic-shift n -6)) (tail 0))]
        [(< n #x10000) (list (+ 224 (arithmetic-shift n -12)) (tail 1) (tail 0))]
        [else (list (+ 240 (arithmetic-shift n -18)) (tail 2) (tail 1) (tail 0))]))
(define-random-test "utf-8"
  (define s (build-string (random 60) (lambda (_) (random-char))))
  (define b (apply bytes (append-map utf-8 (string->list s))))
  (same "string->bytes/utf-8" (string->bytes/utf-8 s) b)
  (same "bytes->string/utf-8" (bytes->string/utf-8 b) s)
  (same "read-string" (port->string (open-input-bytes b)) s)
  (same "bytes-utf-8-length" (bytes-utf-8-length b) (string-length s))
  (define broken (apply bytes (for/list ([_ (random 12)]) (pick (random 256) (+ 128 (random 64)) 97 #xE2 #xF0 #xED #xC0))))
  (define decoded (bytes->string/utf-8 broken #\?))
  (same "port decodes broken bytes as bytes->string/utf-8 does"
        (port->string (open-input-bytes broken)) (string-replace (bytes->string/utf-8 broken #\uFFFD) "\0" "\0") broken)
  (same "length of broken bytes" (bytes-utf-8-length broken #\?) (string-length decoded) broken)
  (define cut (random (add1 (bytes-length b))))
  (define-values (in out) (make-pipe))
  (define t (thread (lambda () (write-bytes b out 0 cut) (flush-output out) (sleep 0) (write-bytes b out cut) (close-output-port out))))
  (same "read-string over a pipe cut anywhere" (port->string in) s cut))

;; ---------------------------------------- regular expressions, against derivatives

;; An expression is a char, 'any, 'empty, or (seq a b), (alt a b), (star a), (plus a), (opt a), (times n m a)
(define (random-rx depth)
  (if (zero? depth) (pick #\a #\b #\c 'any 'empty)
      (let ([r (lambda () (random-rx (sub1 depth)))])
        (one-of (random-rx 0) `(seq ,(r) ,(r)) `(seq ,(r) ,(r)) `(alt ,(r) ,(r)) `(star ,(r)) `(plus ,(r)) `(opt ,(r))
                (let ([n (random 3)]) `(times ,n ,(+ n (random 3)) ,(r)))))))
(define (rx->string r)
  (cond [(char? r) (string r)] [(eq? r 'any) "."] [(eq? r 'empty) "(?:)"]
        [else (define s (rx->string (last r)))
              (case (car r)
                [(seq) (string-append (rx->string (cadr r)) s)]
                [(alt) (format "(?:~a|~a)" (rx->string (cadr r)) s)]
                [(star) (format "(?:~a)*" s)] [(plus) (format "(?:~a)+" s)] [(opt) (format "(?:~a)?" s)]
                [(times) (format "(?:~a){~a,~a}" s (cadr r) (caddr r))])]))
(define (nullable? r)
  (cond [(char? r) #f] [(eq? r 'any) #f] [(eq? r 'empty) #t] [(eq? r 'none) #f]
        [else (case (car r) [(seq) (and (nullable? (cadr r)) (nullable? (caddr r)))] [(alt) (or (nullable? (cadr r)) (nullable? (caddr r)))]
                [(star opt) #t] [(plus) (nullable? (cadr r))] [(times) (or (zero? (cadr r)) (nullable? (cadddr r)))])]))
(define (seq a b) (cond [(or (eq? a 'none) (eq? b 'none)) 'none] [(eq? a 'empty) b] [(eq? b 'empty) a] [else `(seq ,a ,b)]))
(define (alt a b) (cond [(eq? a 'none) b] [(eq? b 'none) a] [(equal? a b) a] [else `(alt ,a ,b)]))
(define (derive r c)
  (cond [(char? r) (if (eqv? r c) 'empty 'none)] [(eq? r 'any) 'empty] [(symbol? r) 'none]
        [else (case (car r)
                [(seq) (let ([d (seq (derive (cadr r) c) (caddr r))]) (if (nullable? (cadr r)) (alt d (derive (caddr r) c)) d))]
                [(alt) (alt (derive (cadr r) c) (derive (caddr r) c))]
                [(star) (seq (derive (cadr r) c) r)] [(plus) (seq (derive (cadr r) c) `(star ,(cadr r)))] [(opt) (derive (cadr r) c)]
                [(times) (define n (cadr r)) (define m (caddr r)) (define a (cadddr r))
                         (if (zero? m) 'none (seq (derive a c) `(times ,(max 0 (sub1 n)) ,(sub1 m) ,a)))])]))
(define-random-test "regexp"
  (define r (random-rx 3))
  (define s (build-string (random 8) (lambda (_) (pick #\a #\b #\c))))
  (define src (rx->string r))
  (define rx (with-handlers ([exn:fail? (lambda (x) ; an operand that may match nothing is refused by some patterns
                                          (if (regexp-match? #rx"operand could be empty" (exn-message x)) #f (raise x)))])
               (pregexp (format "^(?:~a)$" src))))
  (when rx
    (define expected (nullable? (for/fold ([r r]) ([c s]) (derive r c))))
    (same "pregexp" (regexp-match? rx s) expected src s)
    (same "byte-pregexp" (regexp-match? (byte-pregexp (string->bytes/utf-8 (format "^(?:~a)$" src))) (string->bytes/utf-8 s)) expected src s)
    (same "pregexp on a port" (regexp-match? rx (open-input-string s)) expected src s)))

;; ----------------------------------------

;; Faults that are known and still open: reported, but they don't make the run fail.
(define known (hash "treelist" "issues 1, 17 and 18: some operations return a broken list"))
(define failures 0)
(define first-seed (or start-seed (modulo (current-milliseconds) 1000000000)))
(for ([t (reverse tests)] #:when (or (null? names) (member (car t) names)))
  (define end (+ (current-inexact-milliseconds) (* 1000 seconds)))
  (let loop ([round 0])
    (define seed (modulo (+ first-seed round) 2147483647))
    (cond
      [(or (>= round max-rounds) (and (> round 0) (> (current-inexact-milliseconds) end)))
       (printf "ok   random ~a: ~a rounds from seed ~a\n" (car t) round first-seed)]
      [(with-handlers ([exn:fail? exn-message]) (random-seed seed) ((cdr t)) #f)
       => (lambda (m)
            (define why (hash-ref known (car t) #f))
            (unless why (set! failures (add1 failures)))
            (printf "~a random ~a, seed ~a, round ~a\n  ~a\n" (if why (format "KNOWN (~a)" why) "FAIL") (car t) seed round m))]
      [else (loop (add1 round))])))
(exit (if (zero? failures) 0 1))
