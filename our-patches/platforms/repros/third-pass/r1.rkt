#lang racket/base
;; reader fuzz: any string must give a value, eof, or exn:fail:read; read vs read-syntax agree; write/read round trip
(require racket/list racket/port)
(define toks '("(" ")" "[" "]" "{" "}" "." " . " "#" "'" "`" "," ",@" "#'" "#`" "#," "#,@" "|" "\\" "\"" ";" "#;" "#|" "|#" "\n" " " "a" "b" "1" "2" "0" "-" "+" "/" "e" "x" "#x" "#e" "#i" "#b" "#o" "#d" "#\\" "#\\n" "#\\nul" "#\\newline" "#\\u41" "#\\101" "#\\U110000" "#t" "#f" "#true" "#fals" "#&" "#(" "#2(" "#fl(" "#fx(" "#fl3(" "#s(" "#s((a 1)" "#hash(" "#hasheq(" "#hasheqv(" "#hashalw(" "(a . 1)" "#0=" "#0#" "#1=" "#1#" "#<<" "#<<X\n" "X\n" "\nX" "#%" "#:" "#:k" "#px" "#rx" "#rx#" "#px#\"" "#rx\"" "#\"" "\\x4" "\\u" "\\uD83D\\uDE00" "\\uD83D" "\\U1F600" "\\777" "\\101" "\\\n" "é" "λ" "\u00a0" "\ufeff" "#!" "#! " "#!/x\n" "#~" "#^" "inf.0" "nan.0" "+inf.0" "+i" "@" "#_" "#c" "#C" "#cs" "#ci" "#CS" "#Ci" "#reader" "#lang " "#a" "#h" "\0" "\r" "\t" "~" "#12345678901234567890(" "#99999999=" "#)" "#[" "#{"))
(define v (list->vector toks))
(define seed (string->number (vector-ref (current-command-line-arguments) 0))) (random-seed seed)
(define seen (make-hash))
(define (note k s) (unless (hash-ref seen k #f) (hash-set! seen k #t) (printf "~a\n   on ~s\n" k s)))
(define (rd f s) (with-handlers ([exn:fail:read? (lambda (x) (cons 'readerr (if (exn:fail:read:eof? x) 'eof 'r)))]
                                 [exn:fail? (lambda (x) (note (format "INTERNAL ~a ~a" (object-name f) (let ([m (exn-message x)]) (substring m 0 (min 160 (string-length m))))) s) 'x)])
                   (f (open-input-string s))))
(define end (+ (current-inexact-milliseconds) 25000))
(define n 0)
(let loop () (when (< (current-inexact-milliseconds) end) (set! n (add1 n))
  (define s (apply string-append (for/list ([i (add1 (random 9))]) (vector-ref v (random (vector-length v))))))
  (define th-result #f)
  (define (go) (define a (rd read s)) (define b (rd (lambda (p) (define r (read-syntax 'x p)) (if (syntax? r) (syntax->datum r) r)) s))
     (set! th-result #t)
     (define (err? x) (and (pair? x) (eq? (car x) 'readerr)))
     (cond [(not (eq? (err? a) (err? b))) (note (format "read/read-syntax differ ~a" (list (err? a) (err? b))) s)]
           [(and (err? a) (not (equal? a b))) (note "eof-vs-read differ" s)]
           [(err? a) (void)]
           [(or (eq? a 'x) (eq? b 'x)) (void)]
           [else
             (unless (equal? a b) (note "value differs" (list s a b)))
             (for ([w (list write print)])
             (define o (with-handlers ([exn:fail? (lambda (x) (note (format "WRITE ~a" (exn-message x)) s) "1")]) (parameterize ([print-graph #t]) (define op (open-output-string)) (if (eq? w write) (w a op) (write a op)) (get-output-string op))))
             (unless (eof-object? a)
             (define c (rd read o))
             (unless (equal? a c) (note "round trip" (list s a o c)))))]))
  (define th (thread go)) (unless (sync/timeout 3 th) (note "HANG" s) (kill-thread th))
  (loop)))
(printf "n=~a\n" n)
