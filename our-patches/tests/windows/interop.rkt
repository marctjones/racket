#lang racket/base
;; Racket's local sockets and pipes with other programs: curl, .NET and Node.js. Windows, on a machine of GitHub's.
;; interop.rkt          runs the checks
;; interop.rkt serve    serves at C:\ls-mine\s (a socket) and at the pipes rkt-mine and rkt-all until it is killed, for other-user.ps1
(require racket/unix-socket racket/named-pipe racket/port racket/system racket/string)

(define (serve-lines accept)
  (thread
   (lambda ()
     (let loop ()
       (define-values (in out) (accept))
       (thread (lambda ()
                 (with-handlers ([void void])
                   (define line (read-line in 'any))
                   (cond
                     [(eof-object? line) (void)]
                     [(regexp-match? #rx"^GET " line)
                      (let skip () (unless (member (read-line in 'any) (list "" eof)) (skip)))
                      (write-string "HTTP/1.1 200 OK\r\nContent-Length: 3\r\nConnection: close\r\n\r\nyes" out)]
                     [else (write-string (string-append "got " line "\n") out)]))
                 (close-output-port out)
                 (close-input-port in)))
       (loop)))))

(define status 0)
(define (check what expected got)
  (define ok? (equal? expected got))
  (unless ok? (set! status 1))
  (printf "~a ~a: ~s\n" (if ok? "ok  " "FAIL") what got))

(define (run . command)
  (define o (open-output-string))
  (define exe (find-executable-path (car command)))
  (cond
    [exe
     (parameterize ([current-output-port o] [current-error-port o])
       (define p (apply process*/ports o (open-input-string "") o exe (cdr command)))
       (define control (list-ref p 4))
       (unless (sync/timeout 40 (thread (lambda () (control 'wait))))
         (control 'kill)
         (write-string "NO ANSWER" o)))
     (string-trim (get-output-string o))]
    [else "not installed"]))

(define (net-client pipe)
  (string-append
   "$c = [IO.Pipes.NamedPipeClientStream]::new('.', '" pipe "', 'InOut'); $c.Connect(5000);"
   "$b = [Text.Encoding]::ASCII.GetBytes(\"net`n\"); $c.Write($b, 0, $b.Length); $c.Flush();"
   "[IO.StreamReader]::new($c).ReadLine()"))
(define net-server
  (string-append
   "$s = [IO.Pipes.NamedPipeServerStream]::new('rkt-net', 'InOut', 1, 'Byte', 'Asynchronous'); $s.WaitForConnection();"
   "$r = [IO.StreamReader]::new($s); $l = $r.ReadLine(); $b = [Text.Encoding]::ASCII.GetBytes(\"net got $l`n\");"
   "$s.Write($b, 0, $b.Length); $s.Flush(); $s.WaitForPipeDrain(); Start-Sleep 1"))
(define node-client
  (string-append
   "const s=require('net').connect('\\\\\\\\.\\\\pipe\\\\rkt-t',()=>s.write('node\\n'));"
   "let t='';s.on('data',d=>t+=d);s.on('close',()=>console.log(t.trim()));s.on('error',e=>console.log(e.code))"))
(define node-server
  (string-append
   "const v=require('net').createServer(s=>s.on('data',d=>{s.end('node got '+d);v.close()}));"
   "v.listen('\\\\\\\\.\\\\pipe\\\\rkt-node')"))

(define (ask name line)
  ;; until the other program has made its pipe
  (define-values (in out)
    (let loop ([n 100])
      (with-handlers ([(lambda (e) (and (exn:fail:filesystem? e) (positive? n)))
                       (lambda (e) (sleep 0.2) (loop (sub1 n)))])
        (named-pipe-connect name))))
  (write-string line out)
  (newline out)
  (flush-output out)
  (begin0 (or (sync/timeout 10 (read-line-evt in 'any)) "NO ANSWER")
          (close-output-port out)
          (close-input-port in)))
(define (read-line-evt in mode)
  (define result #f)
  (define t (thread (lambda () (set! result (read-line in mode)))))
  (wrap-evt t (lambda (_) result)))

(cond
  [(equal? (current-command-line-arguments) #("serve"))
   (define s (unix-socket-listen "C:\\ls-mine\\s"))
   (define mine (named-pipe-listen "rkt-mine"))
   (define all (named-pipe-listen "rkt-all" #:access 'everyone))
   (serve-lines (lambda () (unix-socket-accept s)))
   (serve-lines (lambda () (named-pipe-accept mine)))
   (serve-lines (lambda () (named-pipe-accept all)))
   (printf "ready\n")
   (flush-output)
   (sync never-evt)]
  [else
   (check "sockets available" #t unix-socket-available?)
   (define path (build-path (find-system-path 'temp-dir) "rkt-interop"))
   (when (link-exists? path) (delete-file path))
   (define l (unix-socket-listen path))
   (serve-lines (lambda () (unix-socket-accept l)))
   (check "curl to a socket" "yes"
          (run "curl.exe" "-sS" "-m" "10" "--unix-socket" (path->string path) "http://localhost/"))
   (unix-socket-close-listener l)
   (delete-file path)
   (define pl (named-pipe-listen "rkt-t"))
   (serve-lines (lambda () (named-pipe-accept pl)))
   (check ".NET to a pipe" "got net" (run "pwsh.exe" "-NoProfile" "-Command" (net-client "rkt-t")))
   (check "Node.js to a pipe" "got node" (run "node.exe" "-e" node-client))
   (define ns (thread (lambda () (run "pwsh.exe" "-NoProfile" "-Command" net-server))))
   (check "to a pipe of .NET" "net got racket" (ask "rkt-net" "racket"))
   (sync ns)
   (define nn (thread (lambda () (run "node.exe" "-e" node-server))))
   (check "to a pipe of Node.js" "node got racket" (ask "rkt-node" "racket"))
   (sync nn)
   (exit status)])
