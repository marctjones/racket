#lang racket/base
(require "../common/range.rkt"
         "regexp.rkt"
         "lazy-bytes.rkt"
         "interp.rkt"
         "../analyze/must-string.rkt")

(provide search-match
         string-has-must-string?)

;; ------------------------------------------------------------
;; The driver iterates through the input (unless the pattern is
;; anchored) to find a match

(define (search-match rx in pos start-pos end-pos state)
  (define must-string (rx:regexp-must-string rx))
  (cond
   [(not (check-must-string must-string in
                            ;; a lookbehind can find it before `pos`
                            (max start-pos (- pos (rx:regexp-max-lookbehind rx)))
                            end-pos))
    (values #f #f)]
   [else
    (define matcher (rx:regexp-matcher rx))
    (define anchored? (rx:regexp-anchored? rx))
    (define start-range (rx:regexp-start-range rx))
    (define increment-by-byte? (rx:regexp-bytes? rx))
    (define (next pos) (cond
                         [increment-by-byte? (add1 pos)]
                         [(bytes? in)
                          (or (bytes-utf-8-index in 1 #\? pos end-pos)
                              end-pos)]
                         [else
                          (lazy-bytes-utf-8-next in pos end-pos)]))
    (let loop ([pos pos])
      (cond
       [(and anchored? (not (= pos start-pos)))
        (values #f #f)]
       [(and start-range
             (if (bytes? in)
                 (= pos end-pos)
                 (not (lazy-bytes-before-end? in pos end-pos))))
        (values #f #f)]
       [(and start-range
             (not (check-start-range start-range in pos end-pos)))
        (loop (next pos))]
       [else
        (define pos2 (interp matcher in pos start-pos end-pos state))
        (cond
         [pos2 (values pos pos2)]
         [start-range (loop (next pos))]
         [(if (bytes? in)
              (pos . < . end-pos)
              (lazy-bytes-before-end? in pos end-pos))
          (define pos2 (next pos))
          (unless (bytes? in)
            (lazy-bytes-advance! in pos2 #f))
          (loop pos2)]
         [else (values #f #f)])]))]))

;; ------------------------------------------------------------------
;; Checking for a must string (before iterating though the input) can
;; speed up a match failure by avoiding backtracking:

(define (check-must-string must-string in pos end-pos)
  (cond
   [(not must-string) #t]
   [(not (bytes? in)) #t]
   [(bytes? must-string)
    (cond
     [(= 1 (bytes-length must-string))
      ;; Check for a single byte
      (define mc (bytes-ref must-string 0))
      (for/or ([c (in-bytes in pos end-pos)])
        (= c mc))]
     [else
      ;; Check for a byte string
      (define mc1 (bytes-ref must-string 0))
      (for/or ([i (in-range pos (- end-pos (sub1 (bytes-length must-string))))])
        (and (= mc1 (bytes-ref in i))
             (for/and ([c (in-bytes in (add1 i))]
                       [mc (in-bytes must-string 1)])
               (= c mc))))])]
   [else
    ;; Check against a sequence of ranges
    (for/or ([i (in-range pos (- end-pos (sub1 (length must-string))))])
      (let loop ([i i] [l must-string])
        (cond
         [(null? l) #t]
         [else
          (define e (car l))
          (and (rng-in? e (bytes-ref in i))
               (loop (add1 i) (cdr l)))])))]))

;; The same check on the UTF-8 encoding of a character string, without
;; making the encoding
(define (string-has-must-string? must-string in start end)
  (define (matches? e b)
    (if (bytes? e) (rng-in? e b) (eq? e b)))
  ;; Does the rest of the must string match from byte `k` of character `i`?
  ;; `m` is an index into a byte string or the rest of a list
  (define (match-at? m i k)
    (cond
     [(if (bytes? must-string)
          (= m (bytes-length must-string))
          (null? m))
      #t]
     [(= i end) #f]
     [else
      (define c (char->integer (string-ref in i)))
      (and (matches? (if (bytes? must-string) (bytes-ref must-string m) (car m))
                     (utf-8-byte c k))
           (let ([m (if (bytes? must-string) (add1 m) (cdr m))]
                 [k (add1 k)])
             (if (= k (utf-8-size c))
                 (match-at? m (add1 i) 0)
                 (match-at? m i k))))]))
  (cond
   [(not must-string) #t]
   [else
    (define m (if (bytes? must-string) 0 must-string))
    (define e (if (bytes? must-string)
                  (and (positive? (bytes-length must-string))
                       (bytes-ref must-string 0))
                  (and (pair? must-string)
                       (car must-string))))
    (or (not e)
        (let loop ([i start])
          (cond
           [(= i end) #f]
           [else
            (define c (char->integer (string-ref in i)))
            (cond
             [(c . < . 128)
              (or (and (matches? e c)
                       (match-at? m i 0))
                  (loop (add1 i)))]
             [else
              (or (for/or ([k (in-range (utf-8-size c))])
                    (match-at? m i k))
                  (loop (add1 i)))])])))]))

(define (utf-8-size c)
  (cond
   [(c . < . #x80) 1]
   [(c . < . #x800) 2]
   [(c . < . #x10000) 3]
   [else 4]))

;; Byte `k` of the encoding of `c`
(define (utf-8-byte c k)
  (define size (utf-8-size c))
  (define bits (arithmetic-shift c (* -6 (- size k 1))))
  (cond
   [(= size 1) c]
   [(= k 0) (bitwise-ior bits (case size [(2) #xC0] [(3) #xE0] [else #xF0]))]
   [else (bitwise-ior #x80 (bitwise-and bits #x3F))]))

;; ------------------------------------------------------------------
;; Checking for a startup byte can speed up a match failure by
;; avoiding the general pattern checker:

(define (check-start-range start-range in pos end-pos)
  (rng-in? start-range
           (if (bytes? in)
               (bytes-ref in pos)
               (lazy-bytes-ref in pos))))

;; ------------------------------------------------------------------
;; Skip over a UTF-8-encoded character:

(define (lazy-bytes-utf-8-next in pos end-pos)
  (define b (lazy-bytes-ref in pos))
  (cond
    [(b . < . 128) (add1 pos)]
    [else
     (define want
       (cond
         [(= #b11000000 (bitwise-and b #b11100000)) 1]
         [(= #b11100000 (bitwise-and b #b11110000)) 2]
         [(= #b11110000 (bitwise-and b #b11111000)) 3]
         [else 0]))
     (define orig-pos (add1 pos))
     (let loop ([pos orig-pos] [want want])
       (cond
         [(zero? want) pos]
         [(not (lazy-bytes-before-end? in pos end-pos))
          orig-pos]
         [else
          (define b (lazy-bytes-ref in pos))
          (cond
            [(= #b10000000 (bitwise-and b #b11000000))
             (loop (add1 pos) (sub1 want))]
            [else orig-pos])]))]))
