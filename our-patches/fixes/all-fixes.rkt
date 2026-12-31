#lang racket/base
;; Runs the tests and timings of every fix on the build without it and on the build of all patches, and writes
;; down the results of this system. table.rkt makes one table from the results of several. Works on Linux, macOS
;; and Windows; needs a C compiler. Any Racket can run it.
;;
;;   racket all-fixes.rkt --plain <checkout> --main <checkout> --all <checkout> -o <results.rktd>
;;                        [--system <name>] [--rounds <n>] [--part <k>/<n>] [<fix> ...]
;;
;; The checkouts are Racket 9.4, `main` and `all-patches`, each built with `make base`.
;;
;; A fix is a file issue-<number>.rktd beside this one, and whole.rktd is all patches together:
;;   name      what was wrong
;;   before    plain or main: the build without the fix. main is for faults in our own patches.
;;   tests     a list of (<file> <argument> ...): each fails before and passes after
;;   timings   the same: each prints lines "<name><tab><number><tab><unit>", less is better
;;   not-on    optional: #hash((<unix, macosx or windows> . "<why the tests can't run there>") ...)
;;   by-chance  optional: #t when the fault doesn't show in every run. The test then gets up to 4 runs without the fix
;;              to show it, and as many with the fix, which must all pass
;; A fix whose branch patch/<number>-<name> isn't in ../all-patches.txt is left out, because `all-patches` doesn't have it.
;; The files are named from our-patches/. A .rkt runs in the Racket of the build, a .ss in its Chez Scheme, and a
;; .sh with sh, except on Windows. RACKET_SOURCE is the checkout. These arguments stand for something else:
;;   scratch            an empty folder
;;   scheme.boot        the boot file of that name of the build
;;   checked-compiler   the build's compiler, made again with its own checks on (takes a minute or more)
;;
;; Timings go in rounds. In each, the build before, the build after and the build before once more take turns, and
;; the order moves on by one. The second "before" shows how much two runs of the same build differ.
(require racket/cmdline racket/file racket/list racket/runtime-path racket/string racket/system)

(define-runtime-path here ".")
(define ours (simplify-path (build-path here 'up)))
(define checkouts (make-hasheq))
(define out-file #f)
(define rounds 11)
(define system-name (format "~a ~a" (system-type 'os*) (system-type 'arch)))
(define part 1)
(define parts 1)
(define names
  (command-line
   #:once-each
   [("--plain") dir "Racket 9.4, built" (hash-set! checkouts 'plain (path->complete-path dir))]
   [("--main") dir "the branch main, built" (hash-set! checkouts 'main (path->complete-path dir))]
   [("--all") dir "the branch all-patches, built" (hash-set! checkouts 'all (path->complete-path dir))]
   [("-o") file "where the results go" (set! out-file (path->complete-path file))]
   [("--system") name "what to call this system" (set! system-name name)]
   [("--rounds") n "how often each timing runs (default 11)" (set! rounds (string->number n))]
   [("--part") k/n "run only every n-th fix, from the k-th on, to share the work between machines"
               (let ([l (map string->number (string-split k/n "/"))])
                 (set! part (first l))
                 (set! parts (second l)))]
   #:args fix fix))
(define windows? (eq? 'windows (system-type)))
(define scratch-root (make-temporary-file "all-fixes~a" 'directory))
(define (scratch) (make-temporary-file "s~a" 'directory scratch-root))

;; ---------------------------------------- running files

(define (built which) (build-path (hash-ref checkouts which) "racket/src/build"))
(define (racket-of which)
  (build-path (hash-ref checkouts which) "racket" (if windows? "Racket.exe" "bin/racket")))

;; The Chez Scheme of a build: the folder named for the machine type that isn't pb
(define (chez which)
  (define dir (build-path (built which) "cs/c/ChezScheme"))
  (define machine
    (for/first ([d (in-list (directory-list dir))]
                #:when (regexp-match? #rx"^t[a-z0-9]+$" (path->string d))
                #:when (directory-exists? (build-path dir d "bin")))
      d))
  (unless machine (error 'all-fixes "no Chez Scheme in ~a" dir))
  (values (path->string machine)
          (build-path dir machine "bin" machine (if windows? "scheme.exe" "scheme"))
          (build-path dir machine "boot" machine)))

(define compilers (make-hasheq)) ; build -> path
(define (checked-compiler which)
  (hash-ref! compilers which
             (lambda ()
               (define-values (machine scheme boot) (chez which))
               (define source (build-path (hash-ref checkouts which) "racket/src/ChezScheme"))
               (define dir (scratch))
               (define work (build-path dir "w"))
               (make-directory work)
               (define (slashes p) (string-replace (path->string p) "\\" "/"))
               (display-to-file (format "srcdir=~a\nm=pb\ndefaultm=~a\n" (slashes source) machine) (build-path work "Mf-config"))
               (copy-file (build-path source "makefiles/workmain.zuo") (build-path work "main.zuo"))
               (define zuo (for/first ([f (in-list '("bin/zuo" "bin/zuo.exe" "zuo.exe"))]
                                       #:when (file-exists? (build-path (built which) f)))
                             (build-path (built which) f)))
               (unless zuo (error 'all-fixes "no zuo in ~a" (built which)))
               (define-values (ok? output)
                 (run (list zuo "." "boot" "--xpatch" "--host-scheme" (slashes scheme) machine)
                      #:in work #:variables (hash "SCHEMEHEAPDIRS" boot "ZUO_JOBS" "4")))
               (define made (build-path dir (string-append "xc-" machine) "s" "xpatch"))
               (unless (and ok? (file-exists? made)) (error 'all-fixes "making the compiler with checks failed:\n~a" (tail output 3000)))
               made)))

(define time-limit 900) ; seconds
(define (tail s n) (substring s (max 0 (- (string-length s) n))))
(define (run command #:in [dir (current-directory)] #:variables [variables (hash)])
  (define env (environment-variables-copy (current-environment-variables)))
  (for ([(name value) (in-hash variables)])
    (environment-variables-set! env (string->bytes/utf-8 name) (if (path? value) (path->bytes value) (string->bytes/utf-8 value))))
  (define out (open-output-bytes))
  ;; A fault can be that a program never ends, so each has a time limit
  (define limited (make-custodian))
  (define ok? #f)
  (define runner
    (parameterize ([current-custodian limited] [current-subprocess-custodian-mode 'kill] [subprocess-group-enabled #t]
                   [current-environment-variables env] [current-directory dir] [current-input-port (open-input-bytes #"")]
                   [current-output-port out] [current-error-port out])
      (thread (lambda () (set! ok? (apply system* command))))))
  (unless (sync/timeout time-limit runner)
    (write-string (format "\nstopped: no end within ~a seconds\n" time-limit) out))
  (custodian-shutdown-all limited)
  (values ok? (string-replace (bytes->string/utf-8 (get-output-bytes out) #\?) "\r\n" "\n")))

(define (run-file which file+args)
  (define file (path->string (build-path ours (car file+args))))
  (define args
    (for/list ([a (in-list (cdr file+args))])
      (case a
        [(scratch) (scratch)]
        [(scheme.boot) (let-values ([(machine scheme boot) (chez which)]) (build-path boot "scheme.boot"))]
        [(checked-compiler) (checked-compiler which)]
        [else a])))
  (define command
    (cond
      [(regexp-match? #rx"[.]rkt$" file) (list* (racket-of which) file args)]
      [(regexp-match? #rx"[.]ss$" file)
       (define-values (machine scheme boot) (chez which))
       (list* scheme "-B" (build-path boot "petite.boot") "-B" (build-path boot "scheme.boot") "--script" file args)]
      [else (list* (find-executable-path "sh") file args)]))
  (run command #:variables (hash "PLTADDONDIR" (scratch) "RACKET_SOURCE" (hash-ref checkouts which))))

;; ---------------------------------------- tests and timings

(define (say fmt . args) (apply printf fmt args) (flush-output))

;; -> passed every time?, output of the last run, how many runs
(define (run-until-failure which file+args most)
  (let loop ([n 1])
    (define-values (ok? out) (run-file which file+args))
    (if (and ok? (< n most)) (loop (add1 n)) (values ok? out n))))

;; -> 'fixed, 'passes-before, 'fails-after, or a string: why it didn't run
(define (test before file+args by-chance?)
  (cond
    [(and windows? (regexp-match? #rx"[.]sh$" (car file+args))) "needs a Unix shell and C compiler"]
    [else
     (define-values (before-ok? before-out runs) (run-until-failure before file+args (if by-chance? 4 1)))
     (define-values (after-ok? after-out _runs) (run-until-failure 'all file+args runs))
     (when by-chance? (say "~a runs\n" runs))
     (say "~a\n--- ~a: ~a\n~a--- all patches: ~a\n~a\n" (car file+args)
          before (if before-ok? "passes" "fails") (tail before-out 4000)
          (if after-ok? "passes" "FAILS") (tail after-out 4000))
     (cond [(not after-ok?) 'fails-after] [before-ok? 'passes-before] [else 'fixed])]))

;; -> a list of (list name value unit)
(define (measure which file+args)
  (define-values (ok? out) (run-file which file+args))
  (unless ok? (error 'all-fixes "~a failed in ~a:\n~a" (car file+args) which (tail out 3000)))
  (for*/list ([line (in-list (string-split out "\n"))]
              [parts (in-value (string-split line "\t"))]
              #:when (= 3 (length parts)))
    (list (first parts) (string->number (second parts)) (third parts))))

;; -> a list of (list name unit values-before values-after values-before-again), or a string: what failed.
;; A line that only one of the builds prints, because the other fails there, is left out.
(define timings-done (make-hash)) ; fixes can share a timing
(define (timing before file+args)
  (hash-ref! timings-done (cons before file+args)
             (lambda ()
               (with-handlers ([exn:fail? (lambda (e) (say "~a\n" (exn-message e)) "the timing failed")])
                 (define turns (list (cons 'before before) (cons 'after 'all) (cons 'again before)))
                 (define results
                   (for*/list ([r (in-range rounds)]
                               [turn (in-list (append (drop turns (modulo r 3)) (take turns (modulo r 3))))])
                     (cons (car turn) (measure (cdr turn) file+args))))
                 (define (lines kind) (append* (for/list ([r (in-list results)] #:when (eq? kind (car r))) (cdr r))))
                 (define-values (b a c) (values (lines 'before) (lines 'after) (lines 'again)))
                 (define (values-of name l) (for/list ([x (in-list l)] #:when (equal? name (first x))) (second x)))
                 (for/list ([line (in-list (remove-duplicates b #:key first))] #:when (assoc (first line) a))
                   (define row (list (first line) (third line) (values-of (first line) b) (values-of (first line) a) (values-of (first line) c)))
                   (say "~s\n" row)
                   row)))))

(define listed (file->lines (build-path ours "all-patches.txt")))
(define (in-all-patches? number)
  (or (not number)
      (ormap (lambda (line) (string-prefix? line (format "patch/~a-" number))) listed)))

(define (run-fix file)
  (define fix (call-with-input-file file read))
  (define number (cond [(regexp-match #rx"issue-([0-9]+)" (path->string file)) => (lambda (m) (string->number (cadr m)))] [else #f]))
  (define before (hash-ref fix 'before))
  (define left-out? (not (in-all-patches? number)))
  (define why-not (hash-ref (hash-ref fix 'not-on (hash)) (system-type) #f))
  (say "\n===== ~a ~a\n" (or number "") (hash-ref fix 'name))
  (when left-out? (say "left out: not in all-patches.txt\n"))
  (define t (current-inexact-milliseconds))
  (define tests
    (for/list ([f (in-list (hash-ref fix 'tests))] #:unless left-out?)
      (list (car f)
            (or why-not
                (with-handlers ([exn:fail? (lambda (e) (say "~a\n" (exn-message e)) "it could not be set up")]) (test before f (hash-ref fix 'by-chance #f)))))))
  (define timings (for/list ([f (in-list (hash-ref fix 'timings))] #:unless left-out?) (list (car f) (timing before f))))
  (say "(~a s)\n" (quotient (round (inexact->exact (- (current-inexact-milliseconds) t))) 1000))
  (hash 'number number 'name (hash-ref fix 'name) 'before before 'left-out? left-out? 'tests tests 'timings timings))

(define (file-name f) (let-values ([(dir name dir?) (split-path f)]) name))
(define fixes
  (for/list ([f (in-list
                 (for/list ([f (in-list (directory-list here #:build? #t))]
                            #:when (regexp-match? #rx"(issue-[0-9]+|whole)[.]rktd$" (path->string f))
                            #:when (or (null? names)
                                       (for/or ([n (in-list names)])
                                         (regexp-match? (string-append "(^|-)" (regexp-quote n) "[.]") (path->string (file-name f))))))
                   f))]
             [i (in-naturals)]
             #:when (= (modulo i parts) (sub1 part)))
    f))
(define result
  (dynamic-wind void
                (lambda () (hash 'system system-name 'fixes (map run-fix fixes)))
                (lambda () (delete-directory/files scratch-root #:must-exist? #f))))
(when out-file (call-with-output-file out-file #:exists 'truncate (lambda (o) (write result o))))
