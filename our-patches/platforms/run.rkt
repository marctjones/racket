#lang racket/base
;; racket run.rkt <group> : runs the jobs of one group, each in its own process, and prints what they print.
(require racket/list racket/string racket/file racket/port racket/path)
(define win? (eq? (system-type) 'windows)) (define mac? (eq? (system-type) 'macosx))
(define here (path-only (path->complete-path (find-system-path 'run-file))))
(define racket (let ([p (find-system-path 'exec-file)]) (if (absolute-path? p) p (find-executable-path p))))
(define python (or (find-executable-path (if win? "python.exe" "python3")) (find-executable-path "python")))
(define group (vector-ref (current-command-line-arguments) 0))
(define only (and (> (vector-length (current-command-line-arguments)) 1) (regexp (vector-ref (current-command-line-arguments) 1))))
(unless win? (unless (getenv "LC_ALL") (putenv "LC_ALL" (if mac? "en_US.UTF-8" "C.UTF-8"))))
(define tmp (make-temporary-directory))
;; a copy of the scripts in which Unix-only names fit this system
(define work (build-path tmp "scripts")) (copy-directory/files here work)
(define scratch (path->string (build-path tmp "s"))) (make-directory scratch)
(define fwd (string-replace scratch "\\" "/"))
(for ([f (in-directory work)] #:when (regexp-match? #rx"[.](rkt|snip)$" (path->string f)) #:unless (regexp-match? #rx"run.rkt$" (path->string f)))
  (define s (file->string f))
  (define s2 (let* ([s (if win? (string-replace s "\"/dev/null\"" "\"NUL\"") s)] [s (string-replace s "\"/tmp/" (string-append "\"" fwd "/"))]) s))
  (unless (equal? s s2) (display-to-file s2 f #:exists 'truncate)))
(define (r . a) (cons racket a))
(define (ls d rx) (sort (for/list ([f (directory-list (build-path work d))] #:when (regexp-match? rx (path->string f))) (path->string f)) string<?))
(define (seeds n) (range 1 (add1 n)))
;; (list name seconds command stdin-command)
(define jobs
  (case group
    [("fuzz")
     (append
            (for/list ([s (seeds 6)]) (list (format "compiled against interpreted ~a" s) 400 (r "schrun.rkt" (number->string (* 77 s))) #f))
      (list (list "regexps against python" 300 (r "repros/rx.rkt") (list python "-c" "import sys;sys.stdout.write(open('repros/regex-cases.jsonl').read())")))
      (list (list "numbers against python" 200 (r "repros/num.rkt") (list python "repros/num.py" "5"))
            (list "utf-8 against python" 200 (r "repros/utf.rkt") (list python "repros/utf.py")))
      (for/list ([f '("tl" "rp" "path" "ports")]) (list f 200 (r (format "repros/~a.rkt" f) "11") #f)))]
    [("issues")
     (append
      (for/list ([f (ls "issues" #rx"[.]rkt$")] #:unless (regexp-match? #rx"^(40|140|80|6[3-9]|7[0-7]|14[1-4])[a-z]" f)) (list (format "issue ~a" f) 60 (r (string-append "issues/" f)) #f))
      (for/list ([f (ls "issues" #rx"[.]snip$")] #:unless (regexp-match? #rx"^(80|81|99|100)[a-z]" f)) (list (format "issue ~a" f) 30 (r "snip.rkt" (string-append "issues/" f)) #f))
      (for/list ([f '("a" "b" "c" "conf" "d2" "http" "m1" "n2" "n3" "udp" "second-pass/cs" "second-pass/f3" "second-pass/ffi1" "second-pass/loc" "second-pass/loc2" "second-pass/pf" "second-pass/r1" "second-pass/r2" "second-pass/r3" "third-pass/c1" "third-pass/c2" "third-pass/c5" "third-pass/c6" "third-pass/conf3" "third-pass/cyc" "third-pass/hd" "third-pass/keyh" "third-pass/m1" "third-pass/m2" "third-pass/nan" "third-pass/pr" "third-pass/ser" "third-pass/stk" "third-pass/vf" "third-pass/r1" "third-pass/r2" "third-pass/r3")])
        (list f 60 (r (format "repros/~a.rkt" f)) #f)))]
    [("probe") (for/list ([f (ls "probe" #rx"[.]rkt$")]) (list f 240 (r (string-append "probe/" f)) #f))]
    [("win") (for/list ([f (if win? (ls "win" #rx"[.]rkt$") '())]) (list f 150 (r (string-append "win/" f)) #f))]
    [("heap") ; the same probes with checks on every C allocation
     (define exe (if win? "C:\\Racket\\racket-ph.exe" racket))
     (when mac? (putenv "MallocScribble" "1") (putenv "MallocPreScribble" "1") (putenv "MallocGuardEdges" "1") (putenv "MallocCheckHeapStart" "5000") (putenv "MallocCheckHeapEach" "20000"))
     (for/list ([f (append '("probe/files.rkt" "probe/net.rkt" "probe/process.rkt" "probe/args.rkt" "probe/leaks.rkt" "repros/ports.rkt") (if win? '("win/137-console.rkt" "win/139-small.rkt") '()))]) (list f 280 (list exe f) #f))]
    [("random") ; one at a time, because a fault of treelists ends the process on Windows
     (for*/list ([n '("hash" "sort" "number" "compiler" "fasl" "write and read" "strings with joining characters" "json" "utf-8" "regexp" "json entry points" "integer-set" "bit-vector" "queue" "generic sets" "symmetric difference of custom sets" "dict" "icons" "icons of other widths" "files" "symbols without case" "ports" "dates" "command lines")] [s (seeds 2)]) (list (format "random ~a ~a" n s) 60 (r "random.rkt" "--seed" (number->string (* s 1000003)) "--seconds" "12" n) #f))]
    [("more")
     (define ph "C:\\Racket\\racket-ph.exe")
     (append (for/list ([f (ls "more" #rx"[.]rkt$")] #:unless (or (regexp-match? #rx"^(conns|empty-env)" f) (and (not win?) (regexp-match? #rx"^cdb" f)))) (list f 100 (r (string-append "more/" f)) #f))
             (for*/list ([exe (if win? (list racket ph) (list racket))] [a '(("more/empty-env.rkt") ("more/conns.rkt" "20") ("more/conns.rkt" "60") ("more/conns.rkt" "100") ("more/conns.rkt" "300"))]) (list (format "~a~a" (if (equal? exe ph) "PAGE HEAP " "") a) 60 (cons exe a) #f))
             (if win? (list (list "132" 230 (r "win/132-overflow.rkt") #f)) '())
             (list (list "regexps against python" 200 (r "repros/rx.rkt") (list python "-c" "import sys;sys.stdout.write(open('repros/regex-cases.jsonl').read())"))
                   (list "tz" 100 (r "probe/tz.rkt") #f) (list "leaks" 240 (r "probe/leaks.rkt") #f)))]
    [("png") (for/list ([exe (if win? '("C:\\Racket\\racket-ph.exe" "C:\\Racket\\racket-pb.exe") (list racket))] [n '("guard after" "guard before")]) (list (format "palette-png, ~a" n) 200 (list exe "more/palette-png.rkt") #f))]
    [("mac") (list (list "sleep" 100 (r "mac/sleep.rkt") #f) (list "start" 100 (r "mac/start.rkt") #f) (list "textfield" 110 (r "mac/textfield.rkt") #f) (list "canvas" 100 (r "mac/canvas.rkt") #f))]
    [("guiread") ; findings that were made by reading racket-gui
     (define (one n [exe racket] [label ""]) (list (format "~a~a" label n) 90 (list* exe (if win? "guiread/win.rkt" "guiread/mac.rkt") n) #f))
     (if win?
         (append (map one (map list '("297" "298" "299" "300" "301" "302" "303" "304" "307" "308" "310" "310-size" "315" "306-many" "394")))
                 (for/list ([c '("path" "icon" "loads")]) (list (format "sys ~a" c) 280 (r "guiread/sys.rkt" c) #f))
                 (list (one '("306-long" "200")) (one '("306-long" "6000")) (one '("306-long" "6000") "C:\\Racket\\racket-ph.exe" "PAGE HEAP ") (one '("310-size") "C:\\Racket\\racket-ph.exe" "PAGE HEAP ")))
         (cons (list "sys loads" 200 (r "guiread/sys.rkt" "loads") #f) (map one (map list '("301" "311" "312" "313" "315" "316" "396")))))]
    [("gui") (for/list ([f (ls "gui" #rx"[.]rkt$")]) (list f 280 (r (string-append "gui/" f)) #f))]
    [("time") (append (for/list ([f (ls "issues" #rx"^(6[3-9]|7[0-7]|14[1-4])a[.]rkt$")]) (list (format "issue ~a" f) 120 (r (string-append "issues/" f)) #f))
                      (for/list ([f (ls "time" #rx"[.]rkt$")]) (list f 240 (r (string-append "time/" f)) #f)))]))
(define at-once (if (member group '("time" "guiread" "mac")) 1 4))
(define gate (make-semaphore at-once)) (define out-lock (make-semaphore 1))
(current-directory work)
(define (go name secs cmd feed)
  (define t0 (current-inexact-milliseconds))
  (define data (and feed (let-values ([(p o i e) (apply subprocess #f #f (current-error-port) feed)]) (close-output-port i) (begin0 (port->bytes o) (close-input-port o)))))
  (define cust (make-custodian))
  (define-values (p o i e) (parameterize ([current-subprocess-custodian-mode 'kill] [current-custodian cust]) (apply subprocess #f #f 'stdout cmd)))
  (thread (lambda () (with-handlers ([void void]) (when data (write-bytes data i)) (close-output-port i))))
  (define got (open-output-bytes)) (define copy (thread (lambda () (copy-port o got))))
  (define done? (sync/timeout secs p))
  (unless done? (subprocess-kill p #t))
  (sync/timeout 3 copy)
  (define s (bytes->string/utf-8 (get-output-bytes got) #\?))
  (define text (if (> (string-length s) 30000) (string-append (substring s 0 22000) "\n ... cut ...\n" (substring s (- (string-length s) 7500))) s))
  (custodian-shutdown-all cust)
  (call-with-semaphore out-lock
    (lambda () (printf "\n@@@@ ~a | ~a | ~a s\n~a\n" name (if done? (let ([c (subprocess-status p)]) (if (memv c '(0 1)) (format "exit ~a" c) (format "EXIT ~a" c))) "TIME LIMIT")
                       (/ (round (/ (- (current-inexact-milliseconds) t0) 100)) 10.0) text) (flush-output))))
(define ts (for/list ([j jobs] #:when (or (not only) (regexp-match? only (car j))))
  (thread (lambda () (call-with-semaphore gate (lambda () (with-handlers ([exn:fail? (lambda (x) (printf "\n@@@@ ~a | RUNNER ERROR ~a\n" (car j) (exn-message x)))]) (apply go j))))))))
(for-each thread-wait ts)
(with-handlers ([void void]) (delete-directory/files tmp))
(printf "\n@@@@ end of group ~a on ~a ~a, Racket ~a\n" group (system-type) (system-library-subpath #f) (version))
