#lang racket/gui
;; findings of issues 301-316 that were made by reading, on a real Mac: racket mac.rkt <issue>
(require "../p.rkt" ffi/unsafe ffi/unsafe/objc)
(define what (vector-ref (current-command-line-arguments) 0))
(define (settle [s 0.2]) (sleep/yield s) (yield))
(define (win) (define f (new frame% [label "t"] [width 400] [height 300] [x 100] [y 200])) (send f show #t) (settle 0.5) f)
(define (now) (current-inexact-monotonic-milliseconds))
(define _NSInteger _intptr)
(define (nstr x) (tell #:type _string/utf-8 x UTF8String))
(import-class NSApplication NSEvent)
(case what
  [("301") (define f (win)) (for ([d '(horizontal vertical both)]) (send f move 100 200) (settle) (define a (list (send f get-x) (send f get-y))) (send f center d) (settle) (printf "~a: from ~a to ~a\n" d a (list (send f get-x) (send f get-y))))]
  [("311") (define f (new frame% [label "t"] [width 300] [height 200])) (define mb (new menu-bar% [parent f])) (define ms (for/list ([l '("One" "Two" "Three")]) (new menu% [label l] [parent mb]))) (send f show #t) (send f focus) (settle 1)
   (define bar (tell (tell NSApplication sharedApplication) mainMenu))
   (define (titles) (for/list ([i (tell #:type _NSInteger bar numberOfItems)]) (nstr (tell (tell (tell bar itemAtIndex: #:type _NSInteger i) submenu) title))))
   (printf "menu bar: ~s\n" (titles)) (send (cadr ms) set-label "New") (settle) (printf "after set-label \"New\" on the second menu: ~s, its get-label ~s\n" (titles) (send (cadr ms) get-label))
   (send (caddr ms) set-label "Last") (settle) (printf "after set-label \"Last\" on the third: ~s\n" (titles))]
  [("312") (define f (win)) (define a (make-bitmap 512 512)) (define b (make-bitmap 512 512)) (define m (new message% [parent f] [label a])) (settle)
   (for ([r 4]) (gc) (define n (native-memory)) (for ([i 100]) (send m set-label (if (even? i) b a)) (yield)) (settle) (gc) (settle) (printf "set-label with a 512x512 bitmap: ~a KB each\n" (quotient (- (native-memory) n) (* 100 1024))) (flush-output))
   (for ([r 3]) (gc) (define n (native-memory)) (for ([i 50]) (send the-clipboard set-clipboard-bitmap a 0)) (settle) (gc) (settle) (printf "bitmap copied: ~a KB each\n" (quotient (- (native-memory) n) (* 50 1024))) (flush-output))
   (for ([r 3]) (gc) (define n (native-memory)) (for ([i 50]) (send the-clipboard get-clipboard-bitmap 0)) (settle) (gc) (settle) (printf "bitmap pasted: ~a KB each\n" (quotient (- (native-memory) n) (* 50 1024))) (flush-output))]
  [("313") (define f (win)) (define calls 0) (define (lb) (define l (new list-box% [label #f] [parent f] [choices '("a" "b" "c" "d")] [style '(multiple)] [callback (lambda (b e) (set! calls (add1 calls)))])) (settle) l)
   (define (sel l) (settle) (map (lambda (i) (send l get-string i)) (send l get-selections)))
   (define-syntax-rule (try label i e) (let ([l (lb)]) (send l select i #t) (settle) (set! calls 0) (define before (sel l)) ((lambda (it) (e it)) l) (printf "~a: selected ~s, then ~s; callback ran ~a times\n" label before (sel l) calls) (send f delete-child l)))
   (try "delete the first of a b c d" 2 (lambda (l) (send l delete 0))) (try "delete the selected item" 1 (lambda (l) (send l delete 1))) (try "delete the last item" 3 (lambda (l) (send l delete 3)))
   (try "set to w x y z" 2 (lambda (l) (send l set '("w" "x" "y" "z")))) (try "set to w" 2 (lambda (l) (send l set '("w")))) (try "clear" 2 (lambda (l) (send l clear)))]
  [("315") (define f (win)) (for ([n '(1000 2000 4000 8000)]) (define lb (new list-box% [label #f] [parent f] [choices '()])) (define t (now)) (for ([i n]) (send lb append "item")) (define a (- (now) t)) (define t2 (now)) (send lb set (for/list ([i n]) "item")) (printf "~a items: append ~a ms, set ~a ms\n" n (round a) (round (- (now) t2))) (flush-output) (send f delete-child lb))]
  [("396") (define f (win)) (define w 400) (define (mk) (make-gl-bitmap w w (new gl-config%))) (define b (mk)) (printf "make-gl-bitmap: ~a\n" (and b #t))
   (define cgl (ffi-lib "/System/Library/Frameworks/OpenGL.framework/OpenGL")) (define rc (get-ffi-obj "CGLGetPixelFormatRetainCount" cgl (_fun _pointer -> _uint32) (lambda () #f))) (printf "retain count function there: ~a\n" (and rc #t))
   (when b (for ([_ 50]) (mk)) (for ([r 4]) (settle) (gc) (settle) (gc) (define n (native-memory)) (for ([i 200]) (mk) (when (zero? (modulo i 20)) (yield) (collect-garbage))) (settle) (gc) (settle) (gc) (printf "200 OpenGL bitmaps: ~a KB each\n" (quotient (- (native-memory) n) (* 200 1024))) (flush-output))
     (define out (with-output-to-string (lambda () ((dynamic-require 'racket/system 'system*) "/usr/bin/heap" (number->string ((get-ffi-obj "getpid" #f (_fun -> _int)))))))) (for ([l (regexp-split #rx"\n" out)] #:when (regexp-match? #rx"(?i:cgl|pixelformat|glcontext|GLD)" l)) (displayln l))
     (set! w 1000) (define big (mk)) (define plain (make-bitmap 1000 1000)) (define dc (new bitmap-dc% [bitmap (make-bitmap 1000 1000)])) (for ([x (list plain big)] [l '("ordinary" "OpenGL")]) (define t (now)) (for ([_ 5]) (send dc draw-bitmap x 0 0)) (printf "drawing an untouched ~a bitmap of 1000x1000: ~a ms each\n" l (/ (round (* 100 (/ (- (now) t) 5))) 100))))]
  [("316") (define f (win)) (printf "displays: ~a\n" (get-display-count))
   (T* 'play-sound-of-a-missing-file (play-sound "/nowhere/none.wav" #t)) (T* 'and-waiting (play-sound "/nowhere/none.wav" #f))
   (define mb (new menu-bar% [parent f])) (define m (new menu% [label "M"] [parent mb]))
   (for ([k '(prior next home)]) (T* k (begin (new menu-item% [label (symbol->string k)] [parent m] [callback void] [shortcut k]) (settle) (let* ([bar (tell (tell NSApplication sharedApplication) mainMenu)] [sub (tell (tell bar itemAtIndex: #:type _NSInteger 1) submenu)] [n (tell #:type _NSInteger sub numberOfItems)]) (map (lambda (c) (number->string (char->integer c) 16)) (string->list (nstr (tell (tell sub itemAtIndex: #:type _NSInteger (sub1 n)) keyEquivalent))))))))
   (define replaced 0) (define (client) (new (class clipboard-client% (super-new) (inherit add-type) (add-type "TEXT") (define/override (get-data t) "x") (define/override (on-replaced) (set! replaced (add1 replaced))))))
   (send the-clipboard set-clipboard-client (client) 0) (settle) (send the-clipboard set-clipboard-client (client) 0) (settle) (send the-clipboard set-clipboard-string "s" 0) (settle) (send the-clipboard get-clipboard-string 0) (settle) (printf "two clipboard clients replaced: on-replaced ran ~a times\n" replaced)
   (define l (new list-box% [label #f] [parent f] [choices '("a")] [columns '("A" "B")] [style '(single column-headers variable-columns)])) (settle) (T* 'delete-last-column (begin (send l delete-column 1) (settle) (send l get-column-labels)))
   (printf "double click interval: macOS ~a s, racket ~a ms\n" (tell #:type _double NSEvent doubleClickInterval) ((dynamic-require 'mred/private/wx/platform 'get-double-click-time)))])
(flush-output) (exit 0)
