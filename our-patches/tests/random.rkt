#lang racket/base
;; Random tests: each compares a part of Racket with a much simpler way to get the same answer.
;;   racket random.rkt [--seed <n>] [--seconds <s for each>] [<name> ...]
;; A failure prints the seed of its round; `--seed <that> --rounds 1` repeats that round alone.
(require racket/cmdline racket/list racket/string racket/treelist racket/mutable-treelist racket/fasl racket/port
         racket/vector json racket/math racket/set racket/generic racket/stream racket/dict racket/file racket/date racket/tcp racket/system racket/runtime-path compiler/find-exe
         data/bit-vector data/queue file/ico (prefix-in is: data/integer-set))

(define-runtime-path this-file "random.rkt")
(define start-seed #f)
(define seconds 3)
(define max-rounds +inf.0)
(define here? #f)
(define names
  (command-line #:once-each
                [("--seed") n "seed of the first round" (set! start-seed (string->number n))]
                [("--seconds") s "time for each test" (set! seconds (string->number s))]
                [("--rounds") n "rounds at most" (set! max-rounds (string->number n))]
                [("--here") "run tests of known faults in this process too" (set! here? #t)]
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

;; Characters that join with the one after them. They have a test of their own ("strings with joining characters").
(define joining '(#xD4E #x111C2 #x111C3 #x113D1 #x1193F #x11941 #x11A84 #x11A85 #x11A86 #x11A87 #x11A88 #x11A89 #x11D46 #x11F02))
(define (random-char) (let ([n (one-of (random 128) (random #x3000) (random #x110000))]) (if (or (<= #xD800 n #xDFFF) (memv n joining)) #\a (integer->char n))))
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

(define-random-test "strings with joining characters"
  (define s (string-append (random-string) (string (integer->char (list-ref joining (random (length joining))))) (pick "\"" "\\" "\n" "a" "") (random-string)))
  (same "read" (read (open-input-string (format "~s" s))) s (string->list s)))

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

;; ---------------------------------------- libraries that Racket's own suite hardly runs (see suite/coverage.rkt)

(define-random-test "json entry points"
  (define j (random-json 3))
  (define b (jsexpr->bytes j))
  (same "bytes->jsexpr" (bytes->jsexpr b) j b)
  (same "write-json" (let ([o (open-output-bytes)]) (write-json j o) (get-output-bytes o)) b)
  (same "read-json one after the other" (let ([in (open-input-bytes (bytes-append b #" " b))]) (list (read-json in) (read-json in) (eof-object? (read-json in)))) (list j j #t) b))

(define-random-test "integer-set"
  (define (numbers) (remove-duplicates (for/list ([_ (random 12)]) (random 20))))
  (define (->set l) (for/fold ([s (is:make-range)]) ([n l]) (is:union s (is:make-range n))))
  (define (->list s) (sort (is:foldr cons '() s) <))
  (define a (numbers)) (define b (numbers)) (define sa (->set a)) (define sb (->set b))
  (define (both f) (sort (filter f (range -3 25)) <))
  (define (in? l) (lambda (n) (and (memv n l) #t)))
  (define (check what got f) (same what (->list got) (both f) a b) (same (string-append what " is well formed") (is:well-formed-set? (is:integer-set-contents got)) #t a b))
  (check "union" (is:union sa sb) (lambda (n) (or ((in? a) n) ((in? b) n))))
  (check "intersect" (is:intersect sa sb) (lambda (n) (and ((in? a) n) ((in? b) n))))
  (check "subtract" (is:subtract sa sb) (lambda (n) (and ((in? a) n) (not ((in? b) n)))))
  (check "symmetric-difference" (is:symmetric-difference sa sb) (lambda (n) (not (eq? ((in? a) n) ((in? b) n)))))
  (check "complement" (is:complement sa -3 24) (lambda (n) (not ((in? a) n))))
  (define-values (i a-b b-a) (is:split sa sb))
  (check "split, both" i (lambda (n) (and ((in? a) n) ((in? b) n))))
  (check "split, first only" a-b (lambda (n) (and ((in? a) n) (not ((in? b) n)))))
  (check "split, second only" b-a (lambda (n) (and ((in? b) n) (not ((in? a) n)))))
  (same "count" (is:count sa) (length a) a)
  (same "subset?" (and (is:subset? sa sb) #t) (andmap (in? b) a) a b)
  (for ([n (range -3 25)]) (same "member?" (and (is:member? n sa) #t) ((in? a) n) n a))
  (define parts (is:partition (list sa sb)))
  (same "partition covers the union once" (sort (append-map ->list parts) <) (both (lambda (n) (or ((in? a) n) ((in? b) n)))) a b))

(define-random-test "bit-vector"
  (define l (build-list (random 200) (lambda (_) (zero? (random 2)))))
  (define v (list->bit-vector l))
  (same "bit-vector->list" (bit-vector->list v) l)
  (same "bit-vector-popcount" (bit-vector-popcount v) (count values l) l)
  (same "string" (string->bit-vector (bit-vector->string v)) v)
  (same "in-bit-vector" (for/list ([b (in-bit-vector v)]) b) l)
  (same "for/bit-vector" (for/bit-vector ([b l]) b) v)
  (define from (random (add1 (length l)))) (define to (+ from (random (add1 (- (length l) from)))))
  (same "bit-vector-copy" (bit-vector->list (bit-vector-copy v from to)) (take (drop l from) (- to from)) l from to)
  (same "equal hash codes" (equal-hash-code (list->bit-vector l)) (equal-hash-code v) l)
  (when (pair? l)
    (define i (random (length l)))
    (define w (bit-vector-copy v))
    (bit-vector-set! w i (not (list-ref l i)))
    (same "bit-vector-set!" (bit-vector->list w) (append (take l i) (list (not (list-ref l i))) (drop l (add1 i))) l i)
    (same "the copy is separate" (bit-vector->list v) l i)
    (same "differing vectors" (equal? v w) #f l i)))

(define-random-test "queue"
  (define q (make-queue)) (define l '())
  (for ([i (random 60)])
    (case (random 5)
      [(0 1) (enqueue! q i) (set! l (append l (list i)))]
      [(2) (enqueue-front! q i) (set! l (cons i l))]
      [(3) (unless (null? l) (same "dequeue!" (dequeue! q) (car l)) (set! l (cdr l)))]
      [(4) (define keep? (if (zero? (random 4)) even? (lambda (x) (not (= x (random 60)))))) (define gone (filter (lambda (x) (not (keep? x))) l))
           (queue-filter! q (lambda (x) (not (memv x gone)))) (set! l (filter (lambda (x) (not (memv x gone))) l))])
    (same "queue->list" (queue->list q) l)
    (same "in-queue" (for/list ([x (in-queue q)]) x) l)
    (same "queue-length" (queue-length q) (length l))
    (same "queue-empty?" (queue-empty? q) (null? l))))

;; sets: a list as a set, and a set with only a few methods, so that all others are the library's own
(struct few (l)
  #:methods gen:set
  [(define (set-member? s x) (and (member x (few-l s)) #t))
   (define (set-add s x) (if (member x (few-l s)) s (few (cons x (few-l s)))))
   (define (set-remove s x) (few (remove x (few-l s))))
   (define (set-first s) (car (few-l s)))
   (define (set-empty? s) (null? (few-l s)))
   (define (set-clear s) (few '()))
   (define (set-copy-clear s) (few '()))])
(define-random-test "generic sets"
  (define (numbers) (remove-duplicates (for/list ([_ (random 9)]) (random 10))))
  (define a (numbers)) (define b (numbers)) (define c (numbers))
  (define (sorted s) (sort (set->list s) <))
  (for ([make (list values few list->set list->mutable-set)] [name '(list few set mutable)])
    (define (all what f) ; the same with real sets
      (define (result f x y z) (with-handlers ([exn:fail? exn-message]) (f x y z)))
      (same (format "~a on ~a" what name) (result f (make a) (make b) (make c)) (result f (list->set a) (list->set b) (list->set c)) a b c))
    (unless (eq? name 'mutable)
      (all "set-union" (lambda (a b c) (sorted (set-union a b c))))
      (all "set-intersect" (lambda (a b c) (sorted (set-intersect a b c))))
      (all "set-subtract" (lambda (a b c) (sorted (set-subtract a b c))))
      (unless (eq? name 'few) (all "set-symmetric-difference" (lambda (a b c) (sorted (set-symmetric-difference a b c)))))
      (all "set-add and set-remove" (lambda (a b c) (sorted (set-remove (set-add a 3) 4))))
      (all "set-rest" (lambda (a b c) (if (set-empty? a) 0 (set-count (set-rest a))))))
    (all "set-count" (lambda (a b c) (set-count a)))
    (all "set-empty?" (lambda (a b c) (set-empty? a)))
    (all "subset?" (lambda (a b c) (subset? a b)))
    (all "proper-subset?" (lambda (a b c) (proper-subset? a b)))
    (all "set=?" (lambda (a b c) (set=? a b)))
    (all "set-map" (lambda (a b c) (sort (set-map a add1) <)))
    (all "in-set" (lambda (a b c) (sort (for/list ([x (in-set a)]) x) <)))
    (all "set->stream" (lambda (a b c) (sort (stream->list (set->stream a)) <)))))

(define-random-test "symmetric difference of custom sets"
  (define (numbers) (remove-duplicates (for/list ([_ (random 9)]) (random 10))))
  (define a (numbers)) (define b (numbers))
  (same "set-symmetric-difference" (sort (set->list (set-symmetric-difference (few a) (few b))) <)
        (sort (set->list (set-symmetric-difference (list->set a) (list->set b))) <) a b))

(define-random-test "dict"
  (define keys (shuffle (range 12)))
  (define al (for/list ([k (take keys (random 10))]) (cons k (random 100))))
  (define (sorted d) (sort (dict->list d) < #:key car))
  (define k (random 12))
  (for ([d (list al (make-immutable-hash al) (make-hash al) (let ([h (make-weak-hasheqv)]) (for ([p al]) (hash-set! h (car p) (cdr p))) h))])
    (same "dict-ref" (dict-ref d k 'none) (cond [(assv k al) => cdr] [else 'none]) d k)
    (same "dict-count" (dict-count d) (length al) d)
    (same "dict-has-key?" (dict-has-key? d k) (and (assv k al) #t) d k)
    (same "dict-keys, dict-values" (map cons (dict-keys d) (dict-values d)) (dict->list d))
    (same "in-dict" (sort (for/list ([(k v) (in-dict d)]) (cons k v)) < #:key car) (sorted al) d)
    (same "dict-map" (sort (dict-map d (lambda (k v) k)) <) (sort (map car al) <) d)
    (define set-1 (lambda (l) (cons (cons k 'new) (filter (lambda (p) (not (eqv? k (car p)))) l))))
    (define without (filter (lambda (p) (not (eqv? k (car p)))) al))
    (if (dict-mutable? d)
        (begin (dict-set! d k 'new) (same "dict-set!" (sorted d) (sorted (set-1 al)) k)
               (dict-remove! d k) (same "dict-remove!" (sorted d) (sorted without) k)
               (dict-update! d k (lambda (x) (list x)) 'x) (same "dict-update!" (dict-ref d k) '(x) k))
        (begin (same "dict-set" (sorted (dict-set d k 'new)) (sorted (set-1 al)) d k)
               (same "dict-remove" (sorted (dict-remove d k)) (sorted without) d k)
               (same "dict-update" (dict-ref (dict-update d k (lambda (x) (list x)) 'x) k) (list (dict-ref d k 'x)) d k)))))

(define (check-icons w)
  (define h (one-of (add1 (random 40)) (pick 16 32 48 256)))
  (define argb (let ([b (make-bytes (* 4 w h))]) ; opaque or fully clear, which every depth can hold
                 (for ([i (* w h)]) (when (positive? (random 4)) (bytes-set! b (* 4 i) 255) (for ([j '(1 2 3)]) (bytes-set! b (+ j (* 4 i)) (random 256))))) b))
  (define ico (argb->ico w h argb #:depth 32))
  (define o (open-output-bytes))
  (write-icos (list ico ico) o)
  (define back (read-icos (open-input-bytes (get-output-bytes o))))
  (same "number of icons" (length back) 2)
  (for ([i back])
    (same "size and depth" (list (ico-width i) (ico-height i) (ico-depth i)) (list w h 32))
    (same "pixels" (equal? (ico->argb i) argb) #t w h)))
(define-random-test "icons" (check-icons (one-of (* 8 (add1 (random 8))) 256)))
(define-random-test "icons of other widths" (check-icons (+ (* 8 (random 5)) 1 (random 7))))

(define-random-test "files"
  (define dir (make-temporary-file "random~a" 'directory))
  (define lines (for/list ([_ (random 8)]) (regexp-replace* #rx"[\r\n]" (random-string) "")))
  (define f (build-path dir "a.txt"))
  (dynamic-wind
   void
   (lambda ()
     (display-lines-to-file lines f)
     (same "file->lines" (file->lines f) lines)
     (same "file->bytes-lines" (file->bytes-lines f) (map string->bytes/utf-8 lines))
     (define d (let loop () (let ([d (random-datum 3)]) (if (readable? d) d (loop)))))
     (write-to-file (list d d) f #:exists 'truncate)
     (same "file->value" (file->value f) (list d d))
     (same "file->list" (file->list f) (list (list d d)))
     (make-directory* (build-path dir "sub" "deep"))
     (display-to-file "x" (build-path dir "sub" "deep" "b"))
     (display-to-file "y" (build-path dir "sub" "c"))
     (file-or-directory-modify-seconds f 1000000000)
     (define to (string->path (string-append (path->string dir) "-copy")))
     (copy-directory/files dir to #:keep-modify-seconds? #t)
     (define (names d) (sort (for/list ([p (find-files values d #:skip-filtered-directory? #f)]) (path->string (let ([r (substring (path->string p) (string-length (path->string d)))]) (string->path (string-append "." r))))) string<?))
     (same "copy-directory/files" (names to) (names dir))
     (same "kept time" (file-or-directory-modify-seconds (build-path to "a.txt")) 1000000000)
     (same "copied content" (file->bytes (build-path to "a.txt")) (file->bytes f))
     (same "fold-files counts all" (fold-files (lambda (p kind n) (add1 n)) 0 to) 6)
     (delete-directory/files to)
     (same "deleted" (directory-exists? to) #f)
     (define prefs (build-path dir "prefs"))
     (define ascii (let loop () (let ([d (random-datum 3)]) (if (and (readable? d) (regexp-match? #px"^[[:ascii:]]*$" (format "~s" d))) d (loop)))))
     (put-preferences '(one two) (list ascii 2) void prefs)
     (put-preferences '(two) '(3) void prefs)
     (same "preferences" (list (get-preference 'one (lambda () 'none) 'timestamp prefs) (get-preference 'two void 'timestamp prefs) (get-preference 'three (lambda () 'none) 'timestamp prefs)) (list ascii 3 'none)))
   (lambda () (delete-directory/files dir))))

(define-random-test "symbols without case"
  (define s (string->symbol (random-string)))
  (parameterize ([read-case-sensitive #f])
    (define o (open-output-string))
    (write s o)
    (same "write and read" (read (open-input-string (get-output-string o))) s (get-output-string o))))

(define-random-test "ports"
  (define b (apply bytes (for/list ([_ (random 9000)]) (random 256))))
  (define n (random (add1 (bytes-length b))))
  (same "input-port-append" (port->bytes (input-port-append #t (open-input-bytes (subbytes b 0 n)) (open-input-bytes (subbytes b n)))) b n)
  (same "make-limited-input-port" (port->bytes (make-limited-input-port (open-input-bytes b) n)) (subbytes b 0 n) n)
  (define merged (port->bytes (merge-input (open-input-bytes (make-bytes n 1)) (open-input-bytes (make-bytes 50 2)))))
  (same "merge-input keeps every byte" (list (for/sum ([x merged]) (if (= x 1) 1 0)) (for/sum ([x merged]) (if (= x 2) 1 0))) (list n 50))
  (define-values (o1 o2) (values (open-output-bytes) (open-output-bytes)))
  (define tee (combine-output o1 o2))
  (write-bytes b tee) (close-output-port tee)
  (same "combine-output, first" (get-output-bytes o1) b)
  (same "combine-output, second" (get-output-bytes o2) b)
  (define copy (peeking-input-port (open-input-bytes b)))
  (same "peeking-input-port" (port->bytes copy) b)
  (define peeked (let ([in (open-input-bytes b)]) (make-input-port/read-to-peek 'p (lambda (s) (define r (read-bytes-avail!* s in)) r) #f void)))
  (define amount (min 100 (bytes-length b)))
  (same "peek, then read" (list (peek-bytes amount 0 peeked) (port->bytes peeked)) (list (if (and (zero? amount) (positive? amount)) eof (subbytes b 0 amount)) b))
  (define s (random-string))
  (same "reencode-output-port and back" (let ([o (open-output-bytes)]) (define r (reencode-output-port o "UTF-16LE")) (write-string s r) (close-output-port r) (port->string (reencode-input-port (open-input-bytes (get-output-bytes o)) "UTF-16LE"))) s s)
  (define line-ends (pick 'linefeed 'return-linefeed 'return))
  (define end (case line-ends [(linefeed) "\n"] [(return-linefeed) "\r\n"] [else "\r"]))
  (define ls (for/list ([_ (random 6)]) (build-string (random 5) (lambda (_) (pick #\a #\b)))))
  (same "port->lines" (port->lines (open-input-string (string-append* (map (lambda (l) (string-append l end)) ls))) #:line-mode line-ends) ls line-ends))

(define-random-test "dates"
  (define t (- (random 4000000000) 0))
  (define d (seconds->date t #f))
  (same "date->seconds" (date->seconds d #f) t t)
  (same "find-seconds" (find-seconds (date-second d) (date-minute d) (date-hour d) (date-day d) (date-month d) (date-year d) #f) t t)
  (same "date->julian/scaliger" (date->julian/scaliger d) (+ 2440588 (quotient t 86400)) t)
  (define local (seconds->date t #t))
  (same "local time" (- (date->seconds local) t) (let ([r (- (date->seconds local) t)]) (if (memv r '(0 3600 -3600)) r 0)) t)
  (parameterize ([date-display-format 'iso-8601])
    (define (pad n) (string-append (if (< n 10) "0" "") (number->string n)))
    (same "iso-8601" (date->string d #t) (format "~a-~a-~aT~a:~a:~a" (date-year d) (pad (date-month d)) (pad (date-day d)) (pad (date-hour d)) (pad (date-minute d)) (pad (date-second d))) t)))

(define-random-test "command lines"
  (define n (random 100)) (define words (for/list ([_ (random 4)]) (build-string (add1 (random 4)) (lambda (_) (pick #\a #\b)))))
  (define flags (shuffle (append (if (zero? (random 2)) (list (list "-v")) '()) (list (pick (list "-n" (number->string n)) (list "--num" (number->string n)))) (for/list ([_ (random 3)]) (list "-l" (number->string (random 10)))))))
  (define args (list->vector (append (append* flags) (pick '() (if (null? words) '() '("--"))) words)))
  (define v? #f) (define num #f) (define ls '())
  (define rest
    (command-line #:program "p" #:argv args
                  #:once-each [("-v" "--verbose") "say more" (set! v? #t)] [("-n" "--num") k "a number" (set! num (string->number k))]
                  #:multi [("-l") x "several" (set! ls (cons (string->number x) ls))]
                  #:args rest rest))
  (same "command-line" (list v? num (reverse ls) rest)
        (list (and (member '("-v") flags) #t) n (for/list ([f flags] #:when (equal? (car f) "-l")) (string->number (cadr f))) words) args)
  (define refused (with-handlers ([exn:fail? exn-message]) (command-line #:program "p" #:argv (vector "-z") #:once-each [("-v") "say more" (void)] #:args () 'no)))
  (same "an unknown flag is refused" (regexp-match? #rx"unknown switch: -z" (format "~a" refused)) #t refused))

;; ----------------------------------------

;; Faults that are known and still open: reported, but they don't make the run fail.
(define known (hash "treelist" "issues 1, 17 and 18: some operations return a broken list"
                    "mutable-treelist" "issues 1, 17 and 18: it is made of a treelist"
                    "strings with joining characters" "issue 156"
                    "symmetric difference of custom sets" "issue 150"
                    "icons of other widths" "issue 151"
                    "symbols without case" "issue 152"))
(define failures 0)
(define first-seed (or start-seed (modulo (current-milliseconds) 1000000000)))
(for ([t (reverse tests)] #:when (or (null? names) (member (car t) names)))
  (define end (+ (current-inexact-milliseconds) (* 1000 seconds)))
  (define why (hash-ref known (car t) #f))
  ;; Some known faults read or write the wrong memory and can end the process, so those tests get one of their own
  (define ended?
    (and why (not here?)
         (not (apply system* (find-exe) this-file "--here" "--seed" (number->string first-seed) "--seconds" (number->string seconds)
                     (append (if (= max-rounds +inf.0) '() (list "--rounds" (number->string max-rounds))) (list (car t)))))))
  (when ended? (printf "KNOWN (~a) random ~a, rounds from seed ~a: the process ended\n" why (car t) first-seed))
  (let loop ([round 0])
    (define seed (modulo (+ first-seed round) 2147483647))
    (cond
      [(and why (not here?)) (void)]
      [(or (>= round max-rounds) (and (> round 0) (> (current-inexact-milliseconds) end)))
       (printf "ok   random ~a: ~a rounds from seed ~a\n" (car t) round first-seed)]
      [(with-handlers ([exn:fail? exn-message]) (random-seed seed) ((cdr t)) #f)
       => (lambda (m)
            (unless why (set! failures (add1 failures)))
            (printf "~a random ~a, seed ~a, round ~a\n  ~a\n" (if why (format "KNOWN (~a)" why) "FAIL") (car t) seed round m))]
      [else (loop (add1 round))])))
(exit (if (zero? failures) 0 1))
