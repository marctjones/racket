#lang racket/base
;; Which server certificates a verifying client accepts. The certificates are
;; made for the run with the `openssl` program, and the servers are local.
(require openssl
         net/http-client
         racket/file
         racket/system
         racket/tcp
         racket/port
         "../check.rkt"
         "git-server.rkt")

(define openssl-exe (find-executable-path (if (eq? 'windows (system-type)) "openssl.exe" "openssl")))
(unless openssl-exe
  (printf "skipped: no openssl program to make certificates with\n")
  (exit 0))

(define top (make-temporary-file "tls~a" 'directory))
(define (file name) (path->string (build-path top name)))

(define (openssl! . args)
  (define out (open-output-bytes))
  (unless (parameterize ([current-output-port out] [current-error-port out]
                         [current-directory top])
            (apply system* openssl-exe args))
    (error 'openssl "~s failed: ~a" args (get-output-string out))))

;; Makes <name>.crt and <name>.key, signed by `issuer` (#f => itself)
(define (cert name #:issuer [issuer #f] #:cn [cn name] #:ext [ext '()]
              #:from [from "20200101000000Z"] #:to [to "20400101000000Z"])
  (openssl! "req" "-new" "-newkey" "rsa:2048" "-nodes" "-keyout" (file (string-append name ".key"))
            "-subj" (string-append "/CN=" cn) "-out" (file (string-append name ".csr")))
  (call-with-output-file (file (string-append name ".ext"))
    (lambda (o) (for ([line (in-list ext)]) (fprintf o "~a\n" line))))
  ;; `openssl ca` is the command that lets both dates be chosen
  (call-with-output-file (file "ca.cnf") #:exists 'truncate
    (lambda (o)
      (fprintf o "[ca]\ndefault_ca=d\n[d]\ndatabase=index\nnew_certs_dir=.\nserial=serial\ndefault_md=sha256\npolicy=p\nunique_subject=no\nemail_in_dn=no\n[p]\ncommonName=supplied\n")))
  (call-with-output-file (file "index") #:exists 'truncate void)
  (call-with-output-file (file "serial") #:exists 'truncate
    (lambda (o) (fprintf o "~x\n" (+ #x100000 (random 1000000)))))
  (apply openssl! "ca" "-batch" "-notext" "-config" (file "ca.cnf") "-in" (file (string-append name ".csr"))
         "-out" (file (string-append name ".crt")) "-startdate" from "-enddate" to "-extfile" (file (string-append name ".ext"))
         (if issuer
             (list "-cert" (file (string-append issuer ".crt")) "-keyfile" (file (string-append issuer ".key")))
             (list "-selfsign" "-keyfile" (file (string-append name ".key"))))))

(define ca-ext '("basicConstraints=critical,CA:TRUE" "keyUsage=critical,keyCertSign,cRLSign"))
(define (leaf-ext san [usage "serverAuth"])
  (append (list "basicConstraints=critical,CA:FALSE" (string-append "extendedKeyUsage=" usage))
          (if san (list (string-append "subjectAltName=" san)) '())))

(cert "root" #:ext ca-ext)
(cert "other-root" #:ext ca-ext)
(cert "middle" #:issuer "root" #:ext ca-ext)

(cert "good" #:issuer "root" #:ext (leaf-ext "DNS:localhost"))
(cert "via-middle" #:issuer "middle" #:ext (leaf-ext "DNS:localhost"))
(cert "expired" #:issuer "root" #:ext (leaf-ext "DNS:localhost") #:from "20200101000000Z" #:to "20210101000000Z")
(cert "not-yet" #:issuer "root" #:ext (leaf-ext "DNS:localhost") #:from "20390101000000Z")
(cert "other-name" #:issuer "root" #:ext (leaf-ext "DNS:other.example"))
(cert "cn-but-other-san" #:issuer "root" #:cn "localhost" #:ext (leaf-ext "DNS:other.example"))
(cert "untrusted" #:issuer "other-root" #:ext (leaf-ext "DNS:localhost"))
(cert "self" #:ext (leaf-ext "DNS:localhost"))
(cert "client-only" #:issuer "root" #:ext (leaf-ext "DNS:localhost" "clientAuth"))
(cert "by-leaf" #:issuer "good" #:ext (leaf-ext "DNS:localhost"))
(cert "wild" #:issuer "root" #:ext (leaf-ext "DNS:*.example.com"))
(cert "ip" #:issuer "root" #:ext (leaf-ext "IP:127.0.0.1"))
(cert "ip-as-cn" #:issuer "root" #:cn "127.0.0.1" #:ext (leaf-ext #f))

(define (cat out . names)
  (call-with-output-file (file out) #:exists 'truncate
    (lambda (o)
      (for ([n (in-list names)])
        (write-bytes (file->bytes (file n)) o)))))

;; -> (values port stop-thunk); answers one HTTP request on each connection
(define (serve name chain)
  (cat "chain.pem" chain)
  (define ctx (ssl-make-server-context 'auto))
  (ssl-load-certificate-chain! ctx (file "chain.pem"))
  (ssl-load-private-key! ctx (file (string-append name ".key")) #f)
  (define cust (make-custodian))
  (define port (free-port))
  (parameterize ([current-custodian cust]
                 [error-display-handler void])
    (define l (ssl-listen port 16 #t "127.0.0.1" ctx))
    (thread (lambda ()
              (let loop ()
                (with-handlers ([exn:fail? void])
                  (define-values (i o) (ssl-accept l))
                  (thread (lambda ()
                            (with-handlers ([exn:fail? void])
                              (read-line i)
                              (write-string "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok" o)
                              (close-output-port o)))))
                (loop)))))
  (values port (lambda () (custodian-shutdown-all cust))))

;; A client context that trusts only our root, set up as `ssl-secure-client-context` is
(define (client-context)
  (define ctx (ssl-make-client-context 'auto))
  (ssl-load-verify-root-certificates! ctx (file "root.crt"))
  (ssl-set-verify! ctx #t)
  (ssl-set-verify-hostname! ctx #t)
  ctx)

(define (accepted? thunk)
  (with-handlers ([exn:fail? (lambda (x) #f)]) (thunk) #t))

(define (connect port host ctx)
  (define-values (tcp-i tcp-o) (tcp-connect "127.0.0.1" port))
  (define-values (i o) (ports->ssl-ports tcp-i tcp-o #:context ctx #:mode 'connect
                                         #:hostname host #:close-original? #t))
  (close-input-port i)
  (close-output-port o))

;; certificate, what is in the file the server sends, name the client asks for, to be accepted?
(define cases
  '(["good" ("good.crt") "localhost" #t]
    ["via-middle" ("via-middle.crt" "middle.crt") "localhost" #t]
    ["via-middle" ("via-middle.crt") "localhost" #f]
    ["expired" ("expired.crt") "localhost" #f]
    ["not-yet" ("not-yet.crt") "localhost" #f]
    ["other-name" ("other-name.crt") "localhost" #f]
    ["cn-but-other-san" ("cn-but-other-san.crt") "localhost" #f]
    ["untrusted" ("untrusted.crt" "other-root.crt") "localhost" #f]
    ["self" ("self.crt") "localhost" #f]
    ["client-only" ("client-only.crt") "localhost" #f]
    ["by-leaf" ("by-leaf.crt" "good.crt") "localhost" #f]
    ["wild" ("wild.crt") "a.example.com" #t]
    ["wild" ("wild.crt") "A.EXAMPLE.COM" #t]
    ["wild" ("wild.crt") "example.com" #f]
    ["wild" ("wild.crt") "a.b.example.com" #f]
    ["ip" ("ip.crt") "127.0.0.1" #t]
    ["good" ("good.crt") "127.0.0.1" #f]
    ["ip-as-cn" ("ip-as-cn.crt") "127.0.0.1" #f]
    ["good" ("good.crt") "" #f]))

(for ([c (in-list cases)])
  (define-values (name chain host want) (apply values c))
  (define send (string-append name "-sent.pem"))
  (apply cat send chain)
  (define-values (port stop) (serve name send))
  (check-equal (format "certificate ~a, ~a sent, asked for ~s: accepted?" name (length chain) host)
               (accepted? (lambda () (connect port host (client-context))))
               want)
  (stop))

(define (start-connect-proxy)
  (define cust (make-custodian))
  (define port (free-port))
  (parameterize ([current-custodian cust])
    (define l (tcp-listen port 4 #t "127.0.0.1"))
    (thread (lambda ()
              (let loop ()
                (define-values (i o) (tcp-accept l))
                (define target (cadr (regexp-match #rx":([0-9]+) " (read-line i))))
                (let headers () (unless (member (read-line i 'return-linefeed) (list "" eof)) (headers)))
                (define-values (ti to) (tcp-connect "127.0.0.1" (string->number target)))
                (write-string "HTTP/1.1 200 Connection established\r\n\r\n" o)
                (flush-output o)
                (for ([from (list i ti)] [dest (list to o)])
                  (file-stream-buffer-mode dest 'none)
                  (thread (lambda () (copy-port from dest) (close-output-port dest))))
                (loop)))))
  (values port (lambda () (custodian-shutdown-all cust))))

;; the same refusals by way of the 'secure mode, with our root as the only source
(parameterize ([ssl-default-verify-sources (list (file "root.crt"))])
  (for ([c (in-list '(["good" "good.crt" #t] ["other-name" "other-name.crt" #f]
                      ["expired" "expired.crt" #f] ["untrusted" "untrusted.crt" #f]))])
    (define-values (name chain want) (apply values c))
    (define-values (port stop) (serve name chain))
    (check-equal (format "ssl-connect 'secure, certificate ~a" name)
                 (accepted? (lambda ()
                              (define-values (i o) (ssl-connect "localhost" port 'secure))
                              (close-input-port i)
                              (close-output-port o)))
                 want)
    (check-equal (format "http-sendrecv #:ssl? 'secure, certificate ~a" name)
                 (accepted? (lambda ()
                              (define-values (s h i) (http-sendrecv "localhost" "/" #:port port #:ssl? 'secure))
                              (port->bytes i)))
                 want)
    ;; through an HTTP proxy, where the TLS layer is put on an existing connection
    (define-values (proxy-port stop-proxy) (start-connect-proxy))
    (check-equal (format "through a proxy, 'secure, certificate ~a" name)
                 (accepted? (lambda ()
                              (define tunnel
                                (call-with-values
                                 (lambda ()
                                   (http-conn-CONNECT-tunnel "127.0.0.1" proxy-port "localhost" port #:ssl? 'secure))
                                 list))
                              (define-values (s h i) (http-sendrecv "localhost" "/" #:port port #:ssl? tunnel))
                              (port->bytes i)))
                 want)
    (stop-proxy)
    (stop)))

(delete-directory/files top)
(finish)
