#lang racket/base
(require racket/place racket/tcp)
;; a catalog server's reply reaches `read`
(define s (tcp-listen 9581 5 #t "127.0.0.1"))
(void (thread (lambda () (let loop () (define-values (i o) (tcp-accept s)) (let l () (define x (read-line i 'any)) (unless (or (eof-object? x) (string=? x "")) (l))) (write-string "HTTP/1.0 200 OK\r\n\r\n#40000000000(1)" o) (close-output-port o) (close-input-port i) (loop)))))
(sleep 25)
