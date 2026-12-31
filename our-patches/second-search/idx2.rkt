#lang racket/base
;; which part of rendering a long index is slow
(require scribble/base scribble/decode scribble/render racket/list racket/file racket/port profile (prefix-in h: scribble/html-render))
(define d (build-path (find-system-path (quote temp-dir)) "scribbleout"))
(define (idx n) (decode (append (list (title "T")) (for/list ([i n]) (index (list (format "word~a" i)) "w")) (list (index-section)))))
(define (go doc) (parameterize ([current-output-port (open-output-nowhere)]) (render (list doc) (list "doc") #:render-mixin h:render-mixin #:dest-dir d)))
(go (idx 50))
(for ([n '(400 800 1600)]) (define doc (idx n)) (define t (current-inexact-monotonic-milliseconds)) (go doc) (printf "~a entries: ~a ms\n" n (round (- (current-inexact-monotonic-milliseconds) t))))
(define doc (idx 1600))
(define s (open-output-string))
(parameterize ([current-output-port s]) (profile-thunk (lambda () (go doc)) #:delay 0.001))
(define ls (regexp-split #rx"\n" (get-output-string s)))
(define rows (filter values (for/list ([l ls]) (define m (regexp-match #px"^ *\\[\\d+\\]\\s+(\\d+)\\([\\d.]+%\\)\\s+(\\d+)\\(([\\d.]+)%\\)\\s+(\\S.*)$" l)) (and m (list (string->number (cadddr m)) l)))))
(for ([r (take (sort rows > #:key car) (min 12 (length rows)))]) (displayln (cadr r)))
