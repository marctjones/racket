#lang racket/base
;; where a process with page heap ends, from Windows' own debugger
(require racket/system racket/port racket/string)
(define cdb (for/or ([a '("x64" "arm64")]) (define p (format "C:\\Program Files (x86)\\Windows Kits\\10\\Debuggers\\~a\\cdb.exe" a)) (and (file-exists? p) p)))
(printf "debugger: ~a\n" cdb)
(when cdb (for ([args '(("more/conns.rkt" "300") ("more/empty-env.rkt"))])
  (define-values (p o i e) (apply subprocess #f #f 'stdout cdb "-g" "-G" "-c" "r;kb 25;lm m racket*;q" "C:\\Racket\\racket-ph.exe" args)) (close-output-port i)
  (define s (open-output-string)) (define t (thread (lambda () (copy-port o s)))) (unless (sync/timeout 60 p) (subprocess-kill p #t)) (sync/timeout 3 t)
  (define x (get-output-string s)) (printf "== ~a\n~a\n" args (substring x (max 0 (- (string-length x) 5000))))))
