#lang racket/base
(require "../p.rkt" racket/port racket/system racket/file racket/place racket/string)
(define racket (let ([p (find-system-path 'exec-file)]) (if (absolute-path? p) p (find-executable-path p))))
(define-syntax-rule (L e) (T* 'e (let ([ch (make-channel)]) (thread (lambda () (channel-put ch (with-handlers ([void (lambda (x) (list 'EXN (if (exn? x) (exn-message x) x)))]) e)))) (or (sync/timeout 30 ch) 'HANG))))
(define (run . a) (define-values (p o i e) (apply subprocess #f #f #f racket a)) (close-output-port i) (define s (port->string o)) (define es (port->string e)) (subprocess-wait p) (list (subprocess-status p) s es))
(L (run "-l" "racket/base" "-e" "(exit 3)")) (L (run "-l" "racket/base" "-e" "(exit 255)")) (L (run "-l" "racket/base" "-e" "(exit 256)")) (L (run "-l" "racket/base" "-e" "(display \"λ😀\")"))
(L (run "-e" "(write (read-line (open-input-string \"a\\r\\nb\")))"))
(L (let-values ([(p o i e) (subprocess #f #f #f racket "-l" "racket/base" "-e" "(sleep 60)")]) (sleep 1) (subprocess-kill p #f) (define a (and (sync/timeout 2 p) (subprocess-status p))) (subprocess-kill p #t) (list a (and (sync/timeout 3 p) (subprocess-status p)))))
(L (parameterize ([subprocess-group-enabled #t]) (let-values ([(p o i e) (subprocess #f #f #f racket "-e" "(with-handlers ([exn:break? (lambda (x) (display \"got break\"))]) (display \"r\") (flush-output) (sleep 20))")]) (read-char o) (sleep 0.3) (subprocess-kill p #f) (define ended (sync/timeout 4 p)) (subprocess-kill p #t) (list (and ended (subprocess-status p)) (port->string o)))))
;; large amounts both ways
(L (let-values ([(p o i e) (subprocess #f #f #f racket "-e" "(copy-port (current-input-port) (current-output-port))")])
  (define b (apply bytes (for/list ([k 5000]) (modulo (* 31 k) 256)))) (thread (lambda () (for ([_ 4000]) (write-bytes b i)) (close-output-port i)))
  (define got (port->bytes o)) (list (bytes-length got) (for/and ([k (in-range 0 (bytes-length got) 5000)]) (equal? b (subbytes got k (+ k 5000)))))))
;; a reader that goes away
(L (let-values ([(p o i e) (subprocess #f #f #f racket "-l" "racket/base" "-e" "(exit 0)")]) (subprocess-wait p) (with-handlers ([exn:fail? exn-message]) (for ([_ 20]) (write-bytes (make-bytes 100000) i) (flush-output i)) 'no-error)))
(L (let-values ([(p o i e) (subprocess #f #f #f racket "-e" "(with-handlers ([exn:fail? (lambda (x) (eprintf \"~a\" (exn-message x)))]) (for ([_ 200]) (write-bytes (make-bytes 100000)) (flush-output)))")]) (read-bytes 10 o) (close-input-port o) (define es (port->string e)) (list (and (sync/timeout 5 p) (subprocess-status p)) es)))
;; the environment
(L (let ([e (current-environment-variables)]) (environment-variables-set! e #"ZQE" #"") (list (environment-variables-ref e #"ZQE") (getenv "zqe") (and (member #"ZQE" (environment-variables-names e)) #t) (run "-l" "racket/base" "-e" "(write (getenv \"ZQE\"))"))))
(L (begin (putenv "ZQλ" "vλ😀") (list (getenv "ZQλ") (run "-l" "racket/base" "-e" "(write (getenv \"ZQ\u3bb\"))"))))
(L (begin (putenv "ZQL" (make-string 40000 #\x)) (list (string-length (getenv "ZQL")) (run "-l" "racket/base" "-e" "(write (string-length (getenv \"ZQL\")))"))))
(L (let ([e (make-environment-variables)]) (parameterize ([current-environment-variables e]) (run "-l" "racket/base" "-e" "(write 1)"))))
(L (with-output-to-string (lambda () (system "echo hi there")))) (L (with-output-to-string (lambda () (system "echo \"a b\" & echo c")))) (L (list (system "exit 4") (system/exit-code "exit 4")))
(L (find-executable-path "racket")) (L (find-executable-path "no-such-program")) (L (subprocess #f #f #f "no-such-program")) (L (subprocess #f #f #f (find-system-path 'temp-dir)))
(L (let ([d (make-temporary-directory "wλ d~a")]) (parameterize ([current-directory d]) (run "-e" "(write (path->string (current-directory)))"))))
(L (parameterize ([current-directory (find-system-path 'temp-dir)]) (make-directory* "gone1") (parameterize ([current-directory (build-path (find-system-path 'temp-dir) "gone1")]) (delete-directory (current-directory)) (run "-l" "racket/base" "-e" "(write 1)"))))
;; many at once, and a kill of each
(L (let ([ps (for/list ([_ 40]) (call-with-values (lambda () (subprocess #f #f #f racket "-l" "racket/base" "-e" "(sleep 60)")) list))]) (for ([p ps]) (subprocess-kill (car p) #t)) (for ([p ps]) (subprocess-wait (car p))) (for/list ([p ps]) (subprocess-status (car p)))))
;; places
(L (let ([p (dynamic-place ''#%kernel 'list)]) (sync/timeout 5 p)))
(L (list (system-type 'os*) (system-type 'arch) (processor-count) (system-type 'machine) (current-locale) (system-language+country) (locale-string-encoding)))
(L (list (current-command-line-arguments) (current-process-milliseconds) (> (current-gc-milliseconds) 0)))
