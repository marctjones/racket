#lang racket/base
;; Times several builds of Racket against each other, with the programs in this folder. Any Racket can run it:
;;
;;   racket compare.rkt -o results.rktd --rounds 11 --build "9.4=<racket>" --build "fork=<racket>" ... [<group> ...]
;;
;; The groups are start, compile, library, classic, shootout and changed (the timings of our fixes, in ../fixes, but
;; not those for Windows only); without any, all run. The first build is the one the
;; others are compared with, and it takes part twice: the difference between its two series is the noise.
;; In each round every build runs every group once, and the order moves on by one, so that a machine that gets
;; slower or faster for a while does so for all. Nothing else should run on the machine.
;; Results are added to the file after every round, so a run can be stopped, and continued by the same command.
;; report.rkt makes a table from them.
;;
;; Environment: SPEED_BENCHMARKS is the folder tests/racket/benchmarks of the package racket-benchmarks, if this
;; isn't in a checkout of the whole source. SPEED_GUI=1 times loading racket/gui/base too, which needs a screen.
(require racket/cmdline racket/file racket/list racket/runtime-path racket/string racket/system)
(define-runtime-path here ".")

(define out #f)
(define rounds 11)
(define builds '()) ; (list (cons name path) ...)
(define groups
  (command-line
   #:once-each
   [("-o") file "where the results go" (set! out (path->complete-path file))]
   [("--rounds") n "how many rounds there are in the end (default 11)" (set! rounds (string->number n))]
   #:multi
   [("--build") name=racket "a build; the first is the one to compare with"
                (let ([m (regexp-match #rx"^([^=]+)=(.*)$" name=racket)])
                  (unless m (raise-user-error 'compare "expected <name>=<racket>, got ~a" name=racket))
                  (set! builds (append builds (list (cons (cadr m) (path->complete-path (caddr m)))))))]
   #:args group (if (null? group) '("start" "compile" "library" "classic" "shootout" "changed") group)))
(unless (and out (pair? builds)) (raise-user-error 'compare "-o and at least one --build are needed"))
(define again (string-append (caar builds) ", again"))

(define scratch (make-temporary-file "speed~a" 'directory))
(define (run name path . args)
  (define env (environment-variables-copy (current-environment-variables)))
  (define (put! k v) (environment-variables-set! env (string->bytes/utf-8 k) (string->bytes/utf-8 v)))
  ;; each build has its own compiled files for the programs, and no packages of the user's
  (put! "PLTCOMPILEDROOTS" (format "~a~a." (build-path scratch name) (if (eq? 'windows (system-type)) ";" ":")))
  (put! "PLTADDONDIR" (path->string (build-path scratch "addon")))
  (define o (open-output-string))
  (define e (open-output-string))
  (define ok? (parameterize ([current-environment-variables env] [current-output-port o] [current-error-port e]
                             [current-input-port (open-input-string "")] [current-directory scratch])
                (apply system* path args)))
  (unless ok? (eprintf "~a: ~s failed:\n~a\n" name args (get-output-string e)))
  (for*/list ([line (in-list (regexp-split #rx"\r?\n" (get-output-string o)))]
              [parts (in-value (string-split line "\t"))]
              #:when (= 3 (length parts)))
    (list (first parts) (string->number (second parts)) (third parts))))

;; round -> (list (cons build-name lines) ...)
(define done (if (file-exists? out) (file->list out) '()))
(define programs (path->string (simplify-path (path->complete-path (build-path here "programs.rkt")))))
(dynamic-wind
 void
 (lambda ()
   (for ([round (in-range (length done) rounds)])
     (define turns (append builds (list (cons again (cdar builds)))))
     (define k (modulo round (length turns)))
     (define result
       (for*/list ([group (in-list groups)] [b (in-list (append (drop turns k) (take turns k)))])
         ;; the programs are compiled before anything is timed; the second series uses the same files
         (define name (if (equal? (car b) again) (caar builds) (car b)))
         (unless (directory-exists? (build-path scratch name))
           (run name (cdr b) programs "prepare"))
         (cons (car b) (run name (cdr b) programs group))))
     (call-with-output-file out #:exists 'append (lambda (o) (writeln result o)))
     (eprintf "round ~a of ~a done\n" (add1 round) rounds)))
 (lambda () (delete-directory/files scratch #:must-exist? #f)))
