#lang racket/base
;; answers a Windows file dialog from another process: pick.rkt <title> <text for the file name, or CANCEL>
(require ffi/unsafe)
(define u32 (ffi-lib "user32")) (define a (current-command-line-arguments)) (define title (vector-ref a 0)) (define text (vector-ref a 1))
(define find (get-ffi-obj "FindWindowW" u32 (_fun _string/utf-16 _string/utf-16 -> _pointer)))
(define item (get-ffi-obj "GetDlgItem" u32 (_fun _pointer _int -> _pointer)))
(define set-text (get-ffi-obj "SendMessageW" u32 (_fun _pointer _uint32 _intptr _string/utf-16 -> _intptr)))
(define len (get-ffi-obj "SendMessageW" u32 (_fun _pointer _uint32 _intptr _intptr -> _intptr)))
(define post (get-ffi-obj "PostMessageW" u32 (_fun _pointer _uint32 _intptr _intptr -> _bool)))
(define d (let loop ([n 200]) (or (find "#32770" title) (and (> n 0) (begin (sleep 0.1) (loop (sub1 n)))))))
(define (say . r) (apply eprintf r) (flush-output (current-error-port)))
(cond
  [(not d) (say "pick: no dialog called ~a\n" title)]
  [else (sleep 1.5)
   (unless (equal? text "CANCEL") (define e (or (item d 1148) (item d 1152))) (say "pick: name field ~a\n" (and e #t)) (when e (set-text e #xC 0 text) (sleep 0.3) (say "pick: ~a of ~a characters in the field\n" (len e #xE 0 0) (string-length text))) (post d #x111 1 0) (sleep 4))
   (when (find "#32770" title) (say "pick: closing the dialog\n") (post d #x111 2 0))])
