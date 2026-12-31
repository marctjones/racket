#lang racket/base
(require racket/place)
(provide main) (define (main ch) (void))
(module+ main
  (define ps (for/list ([i 6]) (define p (dynamic-place (string->path "/home/user/t/pb3.rkt") 'main)) (place-wait p) p))
  (sleep 0.3)
  (define fs (for/list ([i 40]) (format "/tmp/cf/f~a" i)))
  (define os (for/list ([f fs]) (open-output-file f #:exists 'truncate)))
  (for ([p ps]) (place-break p)) (sleep 0.3)
  (for ([o os]) (close-output-port o))
  (for ([f fs]) (define s (call-with-input-file f (lambda (i) (read-bytes 99 i))))
    (unless (eof-object? s) (printf "~a holds ~s; the program wrote nothing\n" f s))))
