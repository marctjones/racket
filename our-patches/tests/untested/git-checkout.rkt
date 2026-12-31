#lang racket/base
;; `git-checkout` against local servers: it must leave the same files as `git`,
;; over each of its transports
(require net/git-checkout
         racket/file
         racket/list
         racket/string
         "../check.rkt"
         "git-server.rkt")

(define windows? (eq? 'windows (system-type)))
(define top (make-temporary-file "gco~a" 'directory))
(define srv (build-path top "srv"))
(define work (build-path top "work"))
(define repo (build-path srv "repo"))
(make-directory* srv)

;; ---------- a repository with the shapes that the unpacking code treats differently
(random-seed 1)
(define (in-work . args) (apply git "-C" (path->string work) args))
(define (put name content)
  (define p (build-path work name))
  (define-values (dir f d?) (split-path p))
  (make-directory* dir)
  (call-with-output-file p #:exists 'truncate (lambda (o) (write-bytes content o))))
(define (noise n)
  (apply bytes (for/list ([i n]) (random 256))))
(define (commit msg) (in-work "add" "-A") (in-work "commit" "-q" "-m" msg))

(git "init" "-q" (path->string work))
(in-work "symbolic-ref" "HEAD" "refs/heads/master")
(put "empty" #"")
(put "small.txt" #"small\n")
;; the sizes around where objects move from one shared file to files of their own
(for ([n '(255 256 257 4095 4096 4097 65535 65536 65537)])
  (put (format "size/~a" n) (noise n)))
(define big (noise 60000))
(put "big.bin" big)
(put "a/b/c/d/deep.txt" #"deep\n")
(put "name with spaces.txt" #"spaces\n")
(put "uni-\u00e9\u00df\u4e2d.txt" #"unicode\n")
(put "bin/run.sh" #"#!/bin/sh\n")
(in-work "add" "-A")
(in-work "update-index" "--chmod=+x" "bin/run.sh")
(unless windows?
  (file-or-directory-permissions (build-path work "bin/run.sh") #o755)
  (make-file-or-directory-link "../small.txt" (build-path work "a" "link")))
(commit "one")
(define first-id (git/string "-C" (path->string work) "rev-parse" "HEAD"))
(in-work "tag" "light")
(in-work "tag" "-a" "-m" "annotated" "v1")
;; enough small changes to big files that a pack stores them as chains of deltas
(for ([i 40])
  (define at (random (- (bytes-length big) 10)))
  (set! big (bytes-append (subbytes big 0 at) (noise (add1 (random 4000))) (subbytes big (+ at 5))))
  (put "big.bin" big)
  (put "small.txt" (string->bytes/utf-8 (format "small ~a\n" i)))
  (commit (format "change ~a" i)))
(define middle-id (git/string "-C" (path->string work) "rev-parse" "HEAD~20"))
(in-work "branch" "old" "HEAD~30")
(in-work "checkout" "-q" "-b" "feature/x")
(put "feature.txt" #"feature\n")
(commit "feature")
(define feature-id (git/string "-C" (path->string work) "rev-parse" "HEAD"))
(in-work "checkout" "-q" "master")

(git "clone" "-q" "--bare" (path->string work) (path->string repo))
(git "-C" (path->string repo) "repack" "-a" "-d" "-f" "-q" "--depth=50")
(git "-C" (path->string repo) "update-server-info")

;; ---------- what `git` itself checks out
(define (expected ref)
  (define dir (build-path top (format "expected-~a" (regexp-replace* "/" ref "_"))))
  (unless (directory-exists? dir)
    (git "clone" "-q" (path->string repo) (path->string dir))
    (git "-C" (path->string dir) "checkout" "-q" ref))
  dir)

(define (tree dir)
  (for/list ([name (in-list (sort (map path->string (directory-list dir)) string<?))]
             #:unless (equal? name ".git"))
    (define p (build-path dir name))
    (cond
      [(link-exists? p) (list name 'link (path->string (let-values ([(to) (resolve-path p)]) to)))]
      [(directory-exists? p) (list name 'dir (tree p))]
      [else (list name (if windows? 'file (bitwise-and (file-or-directory-permissions p 'bits) #o100))
                  (file->bytes p))])))

(define (first-difference a b)
  (cond
    [(equal? a b) #f]
    [(and (pair? a) (pair? b)) (or (first-difference (car a) (car b)) (first-difference (cdr a) (cdr b)))]
    [else (list a b)]))

;; ---------- each transport, each way of naming a commit, shallow and full
(define-values (git-port stop-git) (start-git-daemon srv))
(define-values (smart-port stop-smart) (start-http-server srv #:smart? #t))
(define-values (dumb-port stop-dumb) (start-http-server srv #:smart? #f))

(define refs
  (list (list 'head "master")
        (list "master" "master")
        (list "old" "origin/old")
        (list "feature/x" "origin/feature/x")
        (list "light" "light")
        (list "v1" "v1")
        (list first-id first-id)
        (list middle-id middle-id)
        (list (substring middle-id 0 10) middle-id)
        (list (substring feature-id 0 8) feature-id)))

(define n 0)
(for* ([transport (in-list (list (list "git" 'git git-port)
                                 (list "smart http" 'http smart-port)
                                 (list "dumb http" 'http dumb-port)))]
       [depth (in-list '(1 #f))]
       [ref (in-list refs)])
  (set! n (add1 n))
  (define dest (build-path top (format "out-~a" n)))
  (define what (format "~a, depth ~a, ref ~a" (car transport) depth (car ref)))
  (with-handlers ([exn:fail? (lambda (x) (check (format "~a: ~a" what (exn-message x)) #f))])
    (define id (git-checkout "127.0.0.1" "repo"
                             #:transport (cadr transport) #:port (caddr transport)
                             #:ref (car ref) #:depth depth #:dest-dir dest
                             #:status-printf void))
    (define want (expected (cadr ref)))
    (define difference (first-difference (tree dest) (tree want)))
    (check (if difference (format "~a: differs: ~a" what (short difference)) what)
           (not difference))
    (check-equal (format "~a: the id returned" what)
                 (git/string "-C" (path->string want) "rev-parse" (string-append id "^{commit}"))
                 (git/string "-C" (path->string want) "rev-parse" "HEAD"))))

;; an id that no commit has, and a name that no ref has, are errors
(for ([ref (list (make-string 40 #\0) "no-such-branch")])
  (check (format "ref ~a is refused" ref)
         (with-handlers ([exn:fail? (lambda (x) #t)])
           (git-checkout "127.0.0.1" "repo" #:port git-port #:ref ref #:dest-dir (build-path top "none")
                         #:status-printf void)
           #f)))

(define-values (old-port stop-old) (start-http-server srv #:smart? #f #:dumb-version "1.0"))
(define outcome
  (let ([ch (make-channel)])
    (define t (thread (lambda ()
                        (channel-put ch (with-handlers ([exn:fail? exn-message])
                                          (git-checkout "127.0.0.1" "repo" #:transport 'http #:port old-port
                                                        #:dest-dir (build-path top "old") #:status-printf void)
                                          'worked)))))
    (or (sync/timeout 60 ch)
        (begin (break-thread t) "no answer in 60 s"))))
(check-equal "dumb http from a server that closes after each answer (HTTP/1.0)" outcome 'worked)
(stop-old)

(stop-git)
(stop-smart)
(stop-dumb)
(delete-directory/files top)
(finish)
