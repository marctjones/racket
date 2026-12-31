#lang racket/base
;; Local Git servers for tests of `net/git-checkout`, so that no network is needed:
;; `git daemon` for the "git" transport, and a small HTTP server that runs
;; `git http-backend` ("smart") or hands out the repository's files ("dumb").
(require racket/system
         racket/port
         racket/string
         racket/tcp
         racket/list)

(provide git-exe git git/string write-tree-repo
         free-port start-git-daemon start-http-server)

(define git-exe (find-executable-path (if (eq? 'windows (system-type)) "git.exe" "git")))

;; Keep the user's Git settings out of the test
(for ([(k v) (in-hash (hash "GIT_AUTHOR_NAME" "t" "GIT_AUTHOR_EMAIL" "t@example.com"
                            "GIT_COMMITTER_NAME" "t" "GIT_COMMITTER_EMAIL" "t@example.com"
                            "GIT_CONFIG_NOSYSTEM" "1"
                            "GIT_CONFIG_GLOBAL" (if (eq? 'windows (system-type)) "NUL" "/dev/null")))])
  (putenv k v))

(define (git/string #:in [in #""] . args)
  (define out (open-output-bytes))
  (unless (parameterize ([current-input-port (open-input-bytes in)]
                         [current-output-port out])
            (apply system* git-exe args))
    (error 'git "failed: ~s" args))
  (string-trim (get-output-string out)))

(define (git . args) (void (apply git/string args)))

;; A bare repository whose one commit has a tree written entry by entry, so that
;; it can hold names that `git add` refuses.
;; An entry is (list mode name content), where content is bytes (a blob) or,
;; for mode "40000", a list of entries.
(define (write-tree-repo dir entries)
  (git "init" "-q" "--bare" (path->string dir))
  (define g (format "--git-dir=~a" dir))
  (define (write-tree entries)
    (define raw
      (apply bytes-append
             (for/list ([e (in-list entries)])
               (define-values (mode name content) (apply values e))
               (define id (if (list? content)
                              (write-tree content)
                              (git/string g "hash-object" "-w" "--stdin" #:in content)))
               (bytes-append (string->bytes/utf-8 mode) #" " name #"\0"
                             (apply bytes (for/list ([i (in-range 0 (string-length id) 2)])
                                            (string->number (substring id i (+ i 2)) 16)))))))
    (git/string g "hash-object" "-w" "-t" "tree" "--literally" "--stdin" #:in raw))
  (define commit (git/string g "commit-tree" (write-tree entries) "-m" "x"))
  (git g "update-ref" "refs/heads/master" commit)
  (git g "symbolic-ref" "HEAD" "refs/heads/master")
  (git g "update-server-info")
  commit)

(define (free-port)
  (define l (tcp-listen 0 4 #t "127.0.0.1"))
  (define-values (h p rh rp) (tcp-addresses l #t))
  (tcp-close l)
  p)

;; -> (values port stop-thunk)
(define (start-git-daemon base)
  (define port (free-port))
  ;; `git daemon` runs another process, so stop them as a group
  (define-values (proc out in err)
    (parameterize ([subprocess-group-enabled #t])
      (subprocess #f #f #f git-exe "daemon" "--reuseaddr" "--export-all"
                "--listen=127.0.0.1" (format "--port=~a" port)
                (format "--base-path=~a" base)
                (path->string base))))
  ;; its messages are of no interest, but must be read
  (for ([p (list out err)])
    (thread (lambda () (copy-port p (open-output-nowhere)))))
  (close-output-port in)
  (let loop ([n 100])
    (with-handlers ([exn:fail:network? (lambda (x)
                                         (when (zero? n) (raise x))
                                         (sleep 0.1)
                                         (loop (sub1 n)))])
      (define-values (i o) (tcp-connect "127.0.0.1" port))
      (close-input-port i)
      (close-output-port o)))
  (values port (lambda () (subprocess-kill proc #t))))

;; Serves the repositories under `base`. With `smart?` it runs `git http-backend`.
;; `on-request` gets each request's line and header lines; if it returns bytes,
;; they are the whole response. A "1.1" server of files keeps a connection open
;; for further requests; a "1.0" one closes it after each.
;; -> (values port stop-thunk)
(define (start-http-server base #:smart? smart? #:on-request [on-request (lambda (line headers) #f)]
                           #:dumb-version [version "1.1"])
  (define cust (make-custodian))
  (define port (free-port))
  (parameterize ([current-custodian cust])
    (define l (tcp-listen port 16 #t "127.0.0.1"))
    (thread
     (lambda ()
       (let loop ()
         (define-values (i o) (tcp-accept l))
         (thread (lambda ()
                   (let requests ()
                     (when (serve i o base smart? on-request version)
                       (flush-output o)
                       (requests)))
                   (close-output-port o)
                   (close-input-port i)))
         (loop)))))
  (values port (lambda () (custodian-shutdown-all cust))))

(define (serve i o base smart? on-request version) ; -> whether to read another request
  (define line (read-line i 'return-linefeed))
  (unless (eof-object? line)
    (define headers
      (for/list ([h (in-producer (lambda () (read-line i 'return-linefeed))
                                 (lambda (x) (or (eof-object? x) (equal? x ""))))])
        h))
    (define (header name)
      (for/or ([h (in-list headers)])
        (define m (regexp-match (format "(?i:^~a): *(.*)$" name) h))
        (and m (cadr m))))
    (define m (regexp-match #rx"^([A-Z]+) ([^ ?]*)(?:[?]([^ ]*))? " line))
    (define-values (method path query) (values (cadr m) (caddr m) (or (cadddr m) "")))
    (cond
      [(on-request line headers) => (lambda (response) (write-bytes response o) #f)]
      [smart?
       (define len (string->number (or (header "Content-Length") "0")))
       (define body (if (positive? len) (read-bytes len i) #""))
       (define env (environment-variables-copy (current-environment-variables)))
       (for ([(k v) (in-hash (hash "GIT_PROJECT_ROOT" (path->string base)
                                   "GIT_HTTP_EXPORT_ALL" "1"
                                   "REQUEST_METHOD" method
                                   "PATH_INFO" path
                                   "QUERY_STRING" query
                                   "CONTENT_TYPE" (or (header "Content-Type") "")
                                   "CONTENT_LENGTH" (number->string (bytes-length body))))])
         (environment-variables-set! env (string->bytes/utf-8 k) (string->bytes/utf-8 v)))
       (define out (open-output-bytes))
       (parameterize ([current-environment-variables env]
                      [current-input-port (open-input-bytes body)]
                      [current-output-port out])
         (system* git-exe "http-backend"))
       (define cgi (get-output-bytes out))
       (define status (regexp-match #rx#"(?m:^Status: ([^\r\n]*))" cgi))
       (write-bytes (bytes-append #"HTTP/1.0 " (if status (cadr status) #"200 OK") #"\r\n" cgi) o)
       #f]
      [else
       (define file (apply build-path base (string-split path "/")))
       (cond
         [(file-exists? file)
          (fprintf o "HTTP/~a 200 OK\r\nContent-Length: ~a\r\nContent-Type: application/octet-stream\r\n\r\n"
                   version (file-size file))
          (call-with-input-file* file (lambda (f) (copy-port f o)))]
         [else (fprintf o "HTTP/~a 404 Not Found\r\nContent-Length: 0\r\n\r\n" version)])
       (equal? version "1.1")])))
