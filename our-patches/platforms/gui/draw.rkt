#lang racket/base
;; drawing findings of issues 81, 82, 83, and what the shipped libraries are (84-87)
(require racket/draw racket/class "../p.rkt" racket/port openssl/libcrypto openssl net/url ffi/unsafe racket/list db/base (prefix-in s: db/sqlite3))
(define (now) (current-inexact-monotonic-milliseconds))
;; 81
(define (rows bm) (define w (send bm get-width)) (define h (send bm get-height)) (define b (make-bytes (* 4 w h))) (send bm get-argb-pixels 0 0 w h b)
  (define ys (for*/list ([y h] #:when (for/or ([x w]) (< (bytes-ref b (+ 1 (* 4 (+ x (* y w))))) 200))) y)) (and (pair? ys) (list (first ys) (last ys))))
(for ([sm '(smoothed aligned unsmoothed)]) (T* (list 'draw-spline sm 'rows) (let* ([bm (make-bitmap 200 200 #f)] [dc (new bitmap-dc% [bitmap bm])]) (send dc set-smoothing sm) (send dc set-scale 0.1 1) (send dc draw-spline 100 100 600 100 1100 100) (rows bm))))
;; 82
(define (enc k) (define bm (make-bitmap 100 100 #f)) (define dc (new bitmap-dc% [bitmap bm])) (for ([i 100]) (send dc set-pen (make-color (random 255) (random 255) 9) 1 'solid) (send dc draw-line 0 i 100 (- 100 i))) (define o (open-output-bytes)) (send bm save-file o k) (get-output-bytes o))
(for ([k '(png jpeg)]) (define b (enc k)) (for ([part '(1/4 1/2 9/10)]) (T* (list 'read-bitmap k 'cut-at part) (let ([r (read-bitmap (open-input-bytes (subbytes b 0 (floor (* part (bytes-length b))))))]) (send r ok?)))))
;; 83
(for ([s '(1.0 2.0)]) (T* (list 'bytes-counted-for-a-1000x1000-bitmap-at-scale s) (let* ([m (mem)] [b (make-bitmap 1000 1000 #:backing-scale s)] [d (- (current-memory-use) m)]) (send b ok?) d)))
;; 84, 86
(T ((get-ffi-obj "OpenSSL_version" libcrypto (_fun _int -> _string)) 0))
(T (let ([c (s:sqlite3-connect #:database 'memory)]) (query-value c "select sqlite_version()")))
(define p (build-path (let-values ([(b n d) (split-path (find-system-path 'exec-file))]) (if (path? b) b (current-directory))) "lib"))
;; 87: speed of drawing
(define bm (make-bitmap 1600 1200)) (define dc (new bitmap-dc% [bitmap bm])) (define src (make-bitmap 800 600)) (void (send (new bitmap-dc% [bitmap src]) clear))
(define-syntax-rule (D label e) (let () (define best (for/fold ([b +inf.0]) ([_ 8]) (define t (now)) e (min b (- (now) t)))) (printf "~a: ~a ms\n" label (/ (round (* 100 best)) 100))))
(send dc set-pen "black" 0 'transparent) (send dc set-brush (make-color 255 0 0 0.5) 'solid)
(D "fill 1600x1200, translucent" (send dc draw-rectangle 0 0 1600 1200)) (D "bitmap 800x600" (send dc draw-bitmap src 0 0)) (send dc set-scale 1.3 1.3) (D "bitmap scaled 1.3" (send dc draw-bitmap src 0 0)) (send dc set-scale 1 1)
(send dc set-smoothing 'smoothed) (D "200 circles" (for ([i 200]) (send dc draw-ellipse (* 5 i) (* 3 i) 60 60)))
(send dc set-font (make-font #:size 12)) (D "text, 200 lines" (for ([i 200]) (send dc draw-text "The quick brown fox jumps over the lazy dog" 5 (* 5 i)))) (D "text measured, 200" (for ([i 200]) (send dc get-text-extent (format "line ~a" i))))
(T (call-with-values (lambda () (send dc get-text-extent "The λ 😀 日本")) list))
;; leaks
(define (try n label f) (for ([_ n]) (f)) (gc) (define rs (for/list ([_ 3]) (define m (native-memory)) (define h (open-handles)) (define r (current-memory-use)) (for ([_ n]) (f)) (gc) (list (quotient (- (current-memory-use) r) n) (quotient (- (native-memory) m) n) (/ (round (* 100.0 (/ (- (open-handles) h) n))) 100)))) (printf "~a~a: ~s\n" (if (or (andmap (lambda (r) (> (cadr r) 30)) rs) (andmap (lambda (r) (> (car r) 30)) rs)) "GROWS " "") label rs))
(printf "per call: Racket bytes, native bytes, handles\n")
(try 400 "bitmap and dc" (lambda () (define b (make-bitmap 50 50)) (define d (new bitmap-dc% [bitmap b])) (send d draw-line 0 0 9 9) (send d set-bitmap #f)))
(try 1000 "font" (lambda () (make-font #:size (+ 5 (random 20)) #:face "Arial")))
(try 1000 "text drawn" (lambda () (send dc draw-text "abc λ 日本 😀" 5 5))) (try 300 "path and region" (lambda () (define p (new dc-path%)) (send p move-to 0 0) (send p line-to 9 9) (send dc draw-path p) (define r (new region% [dc dc])) (send r set-rectangle 0 0 5 5) (send dc set-clipping-region r) (send dc set-clipping-region #f)))
(try 200 "png read" (let ([b (enc 'png)]) (lambda () (read-bitmap (open-input-bytes b))))) (try 200 "jpeg read" (let ([b (enc 'jpeg)]) (lambda () (read-bitmap (open-input-bytes b))))) (try 60 "png cut off" (let ([b (subbytes (enc 'png) 0 3000)]) (lambda () (with-handlers ([void void]) (read-bitmap (open-input-bytes b))))))
(try 1 "get-face-list" (lambda () (get-face-list)))
(try 3 "system certificates loaded" (lambda () (ssl-load-default-verify-sources! (ssl-make-client-context 'auto))))
(T (let ([i (get-pure-port (string->url "https://download.racket-lang.org/"))]) (> (string-length (port->string i)) 100)))
