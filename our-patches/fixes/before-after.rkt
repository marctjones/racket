#lang racket/base
;; Compares two builds of Racket, for the write-ups in this folder: a test that should fail before a
;; patch and pass after it, and a measurement in both. Any Racket can run it:
;;
;;   racket before-after.rkt --before <racket> --after <racket>
;;                           [--test <file.rkt>] [--bench <file.rkt>] [--runs <n>]
;;
;; The builds must have the same configuration. A test exits with 0 when it passes. A measurement
;; prints lines "<name><tab><number><tab><unit>", less is better; the two builds take turns, and the
;; table has the median and the range of the runs. The exit status is 0 when the test did fail
;; before and pass after.
(require racket/cmdline racket/list racket/string racket/system)

(define before #f)
(define after #f)
(define tests '())
(define benches '())
(define runs 7)
(command-line
 #:once-each
 [("--before") racket "The build without the patch" (set! before racket)]
 [("--after") racket "The build with the patch" (set! after racket)]
 [("--runs") n "How often a measurement runs in each build (default 7)" (set! runs (string->number n))]
 #:multi
 [("--test") file "A test to run in both" (set! tests (append tests (list file)))]
 [("--bench") file "A measurement to run in both" (set! benches (append benches (list file)))])
(unless (and before after)
  (raise-user-error 'before-after "--before and --after are both needed"))

;; ---------------------------------------- tests

;; -> (values passed? output)
(define (run racket file)
  (define out (open-output-string))
  (define ok? (parameterize ([current-output-port out] [current-error-port out])
                (system* (find-program racket) file)))
  (values ok? (get-output-string out)))

(define (find-program p)
  (or (find-executable-path p) (raise-user-error 'before-after "no such program: ~a" p)))

(define (compare-test file)
  (define-values (before-ok? before-out) (run before file))
  (define-values (after-ok? after-out) (run after file))
  (printf "## ~a\n\nBefore: ~a\n\n```\n~a```\n\nAfter: ~a\n\n```\n~a```\n\n"
          file
          (if before-ok? "passes, so it does not show the fault" "fails") before-out
          (if after-ok? "passes" "FAILS") after-out)
  (and (not before-ok?) after-ok?))

;; ---------------------------------------- measurements

(struct result (name value unit))

(define (measure racket file)
  (define-values (ok? out) (run racket file))
  (unless ok? (raise-user-error 'before-after "~a failed in ~a:\n~a" file racket out))
  (for*/list ([line (in-list (string-split out "\n"))]
              [parts (in-value (string-split line "\t"))]
              #:when (= 3 (length parts)))
    (result (first parts) (string->number (second parts)) (third parts))))

(define (median l) (list-ref (sort l <) (quotient (length l) 2)))
(define (show n) (if (>= n 100)
                     (number->string (inexact->exact (round n)))
                     (real->decimal-string n (if (>= n 10) 1 2))))
(define (show-all l) (format "~a (~a to ~a)" (show (median l)) (show (apply min l)) (show (apply max l))))

(define (compare-bench file)
  (define pairs
    (for/list ([i (in-range runs)])
      ;; which one goes first alternates too
      (cond
        [(even? i) (define b (measure before file)) (cons b (measure after file))]
        [else (define a (measure after file)) (cons (measure before file) a)])))
  (define (values-of which name)
    (for*/list ([p (in-list pairs)] [r (in-list (which p))] #:when (equal? name (result-name r)))
      (result-value r)))
  (printf "## ~a\n\nMedian of ~a runs, with the range.\n\n" file runs)
  (printf "| | Before | After | Change of the median |\n|---|---|---|---|\n")
  (for ([r (in-list (car (first pairs)))])
    (define b (values-of car (result-name r)))
    (define a (values-of cdr (result-name r)))
    (define change (* 100 (- (/ (median a) (median b)) 1)))
    (printf "| ~a, ~a | ~a | ~a | ~a~a% |\n"
            (result-name r) (result-unit r) (show-all b) (show-all a)
            (if (positive? change) "+" "") (real->decimal-string change 1)))
  (newline))

(define all-ok? (for/and ([ok? (in-list (map compare-test tests))]) ok?))
(for-each compare-bench benches)
(exit (if all-ok? 0 1))
