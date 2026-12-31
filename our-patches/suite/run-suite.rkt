#lang racket/base
;; Runs Racket's own test suite one file at a time, several at once, and writes down what each file did,
;; so that two systems (or two builds) can be compared with compare.rkt. Works on Linux, macOS and Windows.
;;
;;   racket run-suite.rkt [-j <jobs>] [-t <seconds per file>] -o <results.rktd> [<name> ...]
;;
;; With names, only the files whose name contains one of them are run. The packages racket-test-core,
;; racket-test and net-test have to be installed.
(require racket/cmdline racket/file racket/list racket/path racket/port racket/string compiler/find-exe
         racket/future racket/pretty)

(define jobs (max 1 (processor-count)))
(define seconds 600)
(define results-file #f)
(define names
  (command-line
   #:once-each
   [("-j") n "test files at once" (set! jobs (string->number n))]
   [("-t") s "seconds allowed for one file" (set! seconds (string->number s))]
   [("-o") f "where the results go" (set! results-file (path->complete-path f))]
   #:args names names))

(define racket-exe
  (or (find-exe) (error "no racket executable found")))
(define core-dir (path-only (collection-file-path "all.rktl" "tests/racket")))

;; The files that all.rktl and core-tests.rktl load, except the ones that only prepare for others.
(define core-files
  (remove-duplicates
   (for*/list ([f '("core-tests.rktl" "all.rktl")]
               [m (regexp-match* #rx"\\(load-(?:relative|in-sandbox) \"([^\"]+)\"\\)"
                                 (file->string (build-path core-dir f)) #:match-select cadr)]
               #:unless (member m '("loadtest.rktl" "core-tests.rktl")))
     m)))
;; The rest is what .github/scripts/run-racket-tests.sh runs, except the database tests: whole collections and
;; single modules.
(define collections
  '("tests/file" "tests/future" "tests/generic" "tests/json" "tests/match" "tests/net" "tests/setup"
    "tests/stxparse" "tests/syntax" "tests/units" "tests/utils" "tests/xml"))
(define modules
  '("tests/openssl/basic" "tests/openssl/https" "tests/zo-path" "tests/racket/contract/all"))

;; Modules beside the core suite that neither all.rktl nor Racket's own workflows run: places, ffi, custodians,
;; hash codes and more. Each runs with the time and arguments that it sets itself.
(define extra-dir (path-only (collection-file-path "all.rkt" "tests/racket/contract")))
(define extras
  (for/list ([f (directory-list (build-path extra-dir 'up))]
             #:when (regexp-match? #rx"[.]rkt$" (path->string f))
             #:unless (member (path->string f) '("info.rkt" "test.rkt" "enter.rkt"))) ; enter.rkt needs the package pict
    (format "tests/racket/~a" f)))

;; all.rktl runs some files in a sandbox, with its own namespace and a memory limit. Those run the same way here,
;; through a small file that asks for it.
(define sandboxed
  (regexp-match* #rx"\\(load-in-sandbox \"([^\"]+)\"\\)" (file->string (build-path core-dir "all.rktl")) #:match-select cadr))
(define sandbox-dir (make-temporary-file "suite-sandbox~a" 'directory))
(define (core-argument f)
  (cond
    [(member f sandboxed)
     (define (full f) (path->string (build-path core-dir f)))
     (define asking (build-path sandbox-dir f))
     (call-with-output-file asking
       (lambda (o)
         (writeln `(load-relative ,(full "loadtest.rktl")) o)
         (writeln `(load-in-sandbox ,(full f) #:testing ,(full "testing.rktl")) o)))
     (path->string asking)]
    [else f]))

(struct job (name args))
(define all-jobs
  (append (for/list ([f core-files]) (job f (list "-l" "racket/base" "-l" "tests/racket/test" "--" (core-argument f))))
          (for/list ([c collections])
            (job c (list "-l-" "raco" "test" "--timeout" "300" "-c" c)))
          (for/list ([m extras])
            (job m (list "-l-" "raco" "test" (path->string (simplify-path (build-path extra-dir 'up 'up 'up m))))))
          (for/list ([m modules])
            (job m (if (equal? m "tests/racket/contract/all") (list "-l" m) (list "-l-" "raco" "test" "-l" m))))))
(define chosen
  (if (null? names)
      all-jobs
      (filter (lambda (j) (ormap (lambda (n) (string-contains? (job-name j) n)) names)) all-jobs)))

(define (run-one j)
  (define dir (make-temporary-file "suite~a" 'directory))
  (copy-file (build-path core-dir "proc-defs.rktl") (build-path dir "proc-defs.rktl")) ; procs.rktl looks for it here
  (define out (open-output-bytes))
  (define start (current-inexact-milliseconds))
  (define cust (make-custodian))
  (define code
    (parameterize ([current-directory dir]
                   [current-custodian cust]
                   [current-subprocess-custodian-mode 'kill]
                   [subprocess-group-enabled #t])
      (define-values (sp sp-out sp-in sp-err)
        (apply subprocess #f #f 'stdout racket-exe (job-args j)))
      (close-output-port sp-in)
      (define reader (thread (lambda () (copy-port sp-out out))))
      (define done (sync/timeout seconds sp))
      (unless done (subprocess-kill sp #t))
      (sync/timeout 5 reader)
      (if done (subprocess-status sp) 'timeout)))
  (custodian-shutdown-all cust)
  (define secs (/ (round (- (current-inexact-milliseconds) start)) 1000.0))
  (define text (bytes->string/utf-8 (get-output-bytes out) #\?))
  (with-handlers ([exn:fail? void]) (delete-directory/files dir))
  (define (last-number rx)
    (define m (regexp-match* rx text #:match-select cadr))
    (and (pair? m) (string->number (last m))))
  (hash 'name (job-name j)
        'result (cond [(eq? code 'timeout) 'timeout] [(eqv? code 0) 'pass] [else 'fail])
        'exit code
        'seconds secs
        'tests (or (last-number #rx"Performed ([0-9]+) expression tests")
                   (last-number #rx"([0-9]+) tests? passed"))
        'errors (last-number #rx"Errors were \\[([0-9]+)\\]")
        'output (if (eqv? code 0) "" (let ([n (string-length text)]) (substring text (max 0 (- n 3000)))))))

(define queue (make-semaphore jobs))
(define printing (make-semaphore 1))
(define first-results
  (map (lambda (box+thread) (thread-wait (cdr box+thread)) (unbox (car box+thread)))
       (for/list ([j chosen])
         (define b (box #f))
         (cons b (thread (lambda ()
                           (call-with-semaphore queue
                             (lambda ()
                               (set-box! b (run-one j))
                               (define r (unbox b))
                               (call-with-semaphore printing
                                 (lambda ()
                                   (printf "~a ~a  ~a s, ~a tests\n" (hash-ref r 'result) (hash-ref r 'name)
                                           (hash-ref r 'seconds) (or (hash-ref r 'tests) "?"))
                                   (flush-output)))))))))))

;; Four files at once share the memory and the clock. What failed is run once more, alone, and both results
;; are kept: a file that fails only beside others says something too.
(define results
  (for/list ([r first-results] [j chosen])
    (cond
      [(eq? 'fail (hash-ref r 'result))
       (define again (run-one j))
       (printf "alone: ~a ~a  ~a s\n" (hash-ref again 'result) (hash-ref r 'name) (hash-ref again 'seconds))
       (flush-output)
       (hash-set r 'alone (hash-ref again 'result))]
      [else r])))
(delete-directory/files sandbox-dir)

(define summary
  (hash 'version (version) 'vm (system-type 'vm) 'os (system-type 'os) 'arch (system-type 'arch)
        'machine (system-type 'machine) 'results results))
(when results-file
  (call-with-output-file* results-file #:exists 'truncate (lambda (o) (pretty-write summary o))))
(define bad (filter (lambda (r) (not (eq? 'pass (hash-ref r 'result)))) results))
(printf "\n~a files, ~a passed, ~a did not, ~a tests counted\n" (length results)
        (- (length results) (length bad)) (length bad)
        (for/sum ([r results]) (or (hash-ref r 'tests) 0)))
(for ([r bad])
  (printf "\n==== ~a: ~a (exit ~a), alone: ~a\n~a\n" (hash-ref r 'name) (hash-ref r 'result) (hash-ref r 'exit) (hash-ref r 'alone "not run")
          (hash-ref r 'output)))
(exit (if (null? bad) 0 1))
