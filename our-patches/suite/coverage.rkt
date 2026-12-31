#lang racket/base
;; Measures how much of Racket's library code (racket/collects) the test suite runs. Linux and macOS.
;;
;;   racket coverage.rkt compile <folder> [<library> ...]    a second set of compiled files, with counting added
;;   racket coverage.rkt run <folder> [<argument for run-suite.rkt> ...]
;;   racket coverage.rkt report <folder>
;;
;; What it can't see: macros while they run (only phase 0 is counted), and what is compiled into the runtime
;; itself (the expander, the io and thread layers, regexps, Chez Scheme).
;; Needs the packages that run-suite.rkt needs, and errortrace-lib.
(require errortrace/stacktrace racket/unit racket/list racket/file racket/path racket/string racket/runtime-path
         racket/system compiler/find-exe compiler/cm setup/dirs)
(define-runtime-path key-path "coverage-key.rkt")
(define-runtime-path suite-path "run-suite.rkt")
(define args (vector->list (current-command-line-arguments)))
(define mode (car args))
(define dir (path->complete-path (cadr args)))
(define more (cddr args))
(define root (build-path dir "compiled-root"))
(define points-file (build-path dir "points.rktd"))
(define marks-file (build-path dir "marks"))
(define collects (simplify-path (find-collects-dir)))
;; the measured modules refer to the counter as a library, so its file goes into a folder of libraries
(define key-module-name 'rkt-coverage/key)
(define key-collects (build-path dir "collects"))
(define libraries (if (null? more) '("racket" "data" "ffi" "file" "json" "net" "openssl" "syntax" "xml") more))

;; ---------------------------------------- compile

(define points '()) ; (list index path start end), the newest first
(define count 0)
(define index-of-point (make-hash))
(define (point-of e)
  (define src (syntax-source e))
  (and (path? src) (syntax-position e) (syntax-span e)
       (let ([key (list (path->string src) (syntax-position e) (+ (syntax-position e) (syntax-span e)))])
         (hash-ref! index-of-point key (lambda () (set! points (cons (cons count key) points)) (begin0 count (set! count (add1 count))))))))
;; what errortrace's annotator asks for
(define (with-mark mark expr phase) expr)
;; the identifier `hit!` of the counter, as the modules that are compiled see it
(define hit!-id #f)
(define (test-coverage-point body expr phase)
  (define head (let ([l (syntax-e expr)]) (and (pair? l) (identifier? (car l)) (syntax-e (car l)))))
  (define i (and (zero? phase)
                 (not (memq head '(module module* #%module-begin #%plain-module-begin #%require #%provide #%declare begin-for-syntax define-syntaxes)))
                 (point-of expr)))
  (if i #`(begin (#%plain-app #,hit!-id '#,i) #,body) body))
(define profile-key #f)
(define (profiling-enabled) #f)
(define initialize-profile-point void)
(define register-profile-start void)
(define register-profile-done void)
(define-values/invoke-unit/infer stacktrace/errortrace-annotate/key-module-name@)

(define (measured? path)
  (define rel (path->string (find-relative-path collects (simplify-path path))))
  (for/or ([l libraries]) (string-prefix? rel (string-append l "/"))))
;; A module with flattened requires doesn't start the counter that its dependencies need.
(define (without-flattening e)
  (define (drop? x) (equal? (if (syntax? x) (syntax->datum x) x) '(#%declare #:flatten-requires)))
  (define l (and (syntax? e) (syntax->list e)))
  (if (and l (ormap drop? l)) (datum->syntax e (filter (lambda (x) (not (drop? x))) l) e e) e))

(define (compile-all)
  (make-directory* root)
  (make-directory* (build-path key-collects "rkt-coverage"))
  (copy-file key-path (build-path key-collects "rkt-coverage" "key.rkt") #t)
  (current-library-collection-paths (append (current-library-collection-paths) (list key-collects)))
  (define plain (current-compile))
  (define failed '())
  (define (annotating-compile e now?)
    (define src (and (syntax? e) (syntax-source e)))
    (cond [(and src (path? src) (measured? src))
           (with-handlers ([exn:fail? (lambda (x) (set! failed (cons (cons (path->string src) (exn-message x)) failed)) (plain e now?))])
             (plain (errortrace-annotate (without-flattening e)) now?))]
          [else (plain e now?)]))
  (parameterize ([current-namespace (make-base-namespace)]
                 [current-compiled-file-roots (list root)]
                 ;; no inlining: a counted body that moves into another module can't reach the counter there
                 [compile-context-preservation-enabled #t]
                 [current-compile annotating-compile])
    (namespace-require key-module-name)
    (eval `(module coverage-hit '#%kernel (#%require ,key-module-name) (define-values (id) (quote-syntax hit!)) (#%provide id)))
    (set! hit!-id (dynamic-require ''coverage-hit 'id))
    (define (compile-file p) (with-handlers ([exn:fail? (lambda (x) (eprintf "not compiled: ~a\n  ~a\n" p (exn-message x)))]) ((make-caching-managed-compile-zo) p)))
    (for* ([l libraries] [p (in-directory (build-path collects l) (lambda (d) (not (regexp-match? #rx"compiled$" d))))]
           #:when (path-has-extension? p #".rkt"))
      (compile-file p))
    (compile-file suite-path))
  (call-with-output-file* points-file #:exists 'truncate (lambda (o) (write (reverse points) o)))
  (for ([f failed]) (printf "left as it is: ~a\n  ~a\n" (car f) (cdr f)))
  (printf "~a points in ~a libraries\n" count (length libraries)))

;; ---------------------------------------- run and report

(define (run)
  (define n (length (call-with-input-file points-file read)))
  (unless (file-exists? marks-file) (call-with-output-file marks-file (lambda (o) (write-bytes (make-bytes n) o))))
  (putenv "COVERAGE_MARKS" (path->string marks-file))
  (putenv "PLTCOLLECTS" (string-append ":" (path->string key-collects)))
  (putenv "PLTCOMPILEDROOTS" (string-append (path->string root) ":."))
  (apply system* (find-exe) suite-path "-o" (build-path dir "results.rktd") more))

(define (report)
  (define marks (file->bytes marks-file))
  ;; each character belongs to the smallest point around it; a line is run when its first such character is
  (define by-file (make-hash)) ; file -> (start . end) -> run?
  (for ([p (call-with-input-file points-file read)])
    (define spans (hash-ref! by-file (path->string (simplify-path (cadr p) #f)) make-hash))
    (hash-update! spans (cons (caddr p) (cadddr p)) (lambda (run?) (or run? (= 1 (bytes-ref marks (car p))))) #f))
  (define rows
    (for/list ([(file spans) by-file] #:when (measured? file))
      (define ps (for/list ([(span run?) spans]) (list (car span) (cdr span) run?)))
      (define text (file->string file))
      (define state (make-vector (+ 2 (string-length text)) #f))
      (for* ([p (sort ps > #:key (lambda (p) (- (cadr p) (car p))))] [i (in-range (car p) (min (cadr p) (vector-length state)))])
        (vector-set! state i (if (caddr p) 'run 'missed)))
      (define-values (lines missed pos)
        (for/fold ([lines 0] [missed '()] [pos 1]) ([l (string-split text "\n" #:trim? #f)] [n (in-naturals 1)])
          (define first-code (for/first ([c l] [i (in-naturals)] #:unless (memv c '(#\space #\tab #\( #\[ #\) #\]))) i))
          (define s (and first-code (not (regexp-match? #rx"^[ \t]*;" l)) (vector-ref state (min (+ pos first-code) (sub1 (vector-length state))))))
          (values (if s (add1 lines) lines) (if (eq? s 'missed) (cons n missed) missed) (+ pos (string-length l) 1))))
      (list (path->string (find-relative-path collects file)) lines (reverse missed))))
  (define (percent run all) (if (zero? all) "-" (format "~a%" (/ (round (* 1000.0 (/ run all))) 10.0))))
  (define (line name rs)
    (define all (apply + (map cadr rs))) (define missed (apply + (map (lambda (r) (length (caddr r))) rs)))
    (printf "| ~a | ~a | ~a | ~a |\n" name all missed (percent (- all missed) all)))
  (printf "| library | lines of code | not run | run |\n|---|---|---|---|\n")
  (line "all" rows)
  (for ([l libraries]) (line l (filter (lambda (r) (string-prefix? (car r) (string-append l "/"))) rows)))
  (printf "\nFiles with the most lines not run:\n\n| file | lines of code | not run | run |\n|---|---|---|---|\n")
  (for ([r (take (sort rows > #:key (lambda (r) (length (caddr r)))) (min 60 (length rows)))]) (line (car r) (list r)))
  (call-with-output-file* (build-path dir "missed.rktd") #:exists 'truncate
    (lambda (o) (for ([r (sort rows string<? #:key car)] #:unless (null? (caddr r))) (writeln (list (car r) (caddr r)) o)))))

(case mode [("compile") (compile-all)] [("run") (run)] [("report") (report)] [else (error "unknown mode" mode)])
