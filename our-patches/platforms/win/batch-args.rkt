#lang racket/base
;; an argument given to a .bat file: is it run as a command?
(require racket/file racket/port)
(define d (make-temporary-directory)) (current-directory d)
(display-to-file "@echo off\r\necho args: %*\r\n" "show.bat")
(display-to-file "@echo off\r\necho args: %*\r\n" "show.cmd")
(define (go f . a) (define-values (p o i e) (apply subprocess #f #f 'stdout (build-path d f) a)) (close-output-port i) (define s (port->string o)) (subprocess-wait p) (printf "~a ~s => ~s\n" f a s))
(for* ([f '("show.bat" "show.cmd")] [a '("plain" "a b" "&echo INJECTED" "a&echo INJECTED" "\"&echo INJECTED" "\"&echo INJECTED&rem " "%USERNAME%" "a|echo INJECTED")])
  (with-handlers ([exn:fail? (lambda (x) (printf "~a ~s => EXN ~a\n" f a (exn-message x)))]) (go f a)))
