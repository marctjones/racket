;; Support for Windows named pipes.
#lang racket/base
(require racket/contract/base
         (only-in ffi/unsafe free saved-errno)
         ffi/unsafe/atomic
         ffi/unsafe/custodian
         ffi/unsafe/port
         ffi/unsafe/schedule
         ffi/file
         "private/named-pipe-ffi.rkt")
(provide named-pipe-available?
         named-pipe-listener?
         named-pipe-name?
         (contract-out
          [named-pipe-connect
           (->* [named-pipe-name?]
                [#:timeout (or/c #f (>=/c 0))]
                (values input-port? output-port?))]
          [named-pipe-listen
           (->* [named-pipe-name?]
                [(integer-in 1 200)
                 #:access (or/c 'current-user 'everyone string?)]
                named-pipe-listener?)]
          [named-pipe-close-listener
           (-> named-pipe-listener? any)]
          [named-pipe-accept
           (-> named-pipe-listener? (values input-port? output-port?))]
          [named-pipe-accept-evt
           (-> named-pipe-listener? evt?)]))

(define local-prefix "\\\\.\\pipe\\")

;; A name is a string such as "example" or "\\\\.\\pipe\\example"
(define (named-pipe-name? v)
  (and (string? v)
       (not (regexp-match? #rx"[\0/]" v))
       (let ([m (regexp-match #rx"^\\\\\\\\[^\\]+\\\\[pP][iI][pP][eE]\\\\(.*)$" v)])
         (define name (if m (cadr m) v))
         (and (<= 1 (string-length name) 247)
              (not (char=? #\\ (string-ref name 0)))))))

(define (full-name name)
  (cond
    [(regexp-match #rx"^\\\\\\\\[?](.*)$" name)
     ;; the same pipes, and simpler as a path
     => (lambda (m) (string-append "\\\\." (cadr m)))]
    [(regexp-match? #rx"^\\\\\\\\" name) name]
    [else (string-append local-prefix name)]))

(define (local-name? name)
  (regexp-match? #rx"^\\\\\\\\[.]\\\\" (full-name name)))

(define (check-available who)
  (unless named-pipe-available?
    (error who "named pipes are not supported on this platform")))

;; ============================================================
;; Connect

(define (named-pipe-connect name #:timeout [timeout 10])
  (define who 'named-pipe-connect)
  (check-available who)
  (define path (string->path (full-name name)))
  (define deadline (and timeout (+ (current-inexact-monotonic-milliseconds) (* 1000 timeout))))
  ;; Every instance of the pipe can be in use for a moment, until the
  ;; server makes another one
  (let loop ([pause 0.001])
    (define r
      (with-handlers ([(lambda (e)
                         (and (exn:fail:filesystem:errno? e)
                              (equal? (exn:fail:filesystem:errno-errno e)
                                      (cons ERROR_PIPE_BUSY 'windows))))
                       values])
        ;; opens a pipe for overlapped operations, and does not let the
        ;; server act with the identity of this program
        (call-with-values (lambda () (open-input-output-file path #:exists 'update))
                          cons)))
    (cond
      [(pair? r) (values (car r) (cdr r))]
      [(and deadline (>= (current-inexact-monotonic-milliseconds) deadline))
       (error who "every instance of the pipe is in use\n  name: ~e" name)]
      [else
       (sleep pause)
       (loop (min 0.05 (* 2 pause)))])))

;; ============================================================
;; Listen & Accept

;; One end of the pipe, that waits for a client or has one
;;   handle     : the pipe
;;   overlapped : the record for ConnectNamedPipe
;;   state      : 'waiting (the system uses `overlapped`) or 'connected
(struct instance (handle overlapped [state #:mutable]))

;; A Listener is (listener String Nat SecurityAttributes (Listof Instance) Cust-Reg)
;; or closed, which has #f instead of the last two. All fields are used
;; only in atomic mode.
(struct named-pipe-listener (name backlog security [instances #:mutable] [reg #:mutable])
  #:property prop:evt
  (unsafe-poller
   (lambda (self wakeups)
     (if (or (not (named-pipe-listener-instances self))
             (find-connected self))
         (values (list self) #f)
         (begin
           (register-wakeups self wakeups)
           (values #f self))))))

;; make-instance : ... -> (U Instance Nat)
;; The result is an error number if the instance can't be made
(define (make-instance name security first?)
  (define h (CreateNamedPipeW name
                              (bitwise-ior PIPE_ACCESS_DUPLEX
                                           FILE_FLAG_OVERLAPPED
                                           (if first? FILE_FLAG_FIRST_PIPE_INSTANCE 0))
                              PIPE_REJECT_REMOTE_CLIENTS
                              PIPE_UNLIMITED_INSTANCES
                              65536 65536 ; advice about buffers
                              0
                              security))
  (cond
    [(eqv? h INVALID-HANDLE) (saved-errno)]
    [else
     (define event (CreateEventW #t #f))
     (cond
       [(eqv? event 0)
        (define errno (saved-errno))
        (CloseHandle h)
        errno]
       [else
        (define inst (instance h (make-overlapped 0 0 0 0 event) 'connected))
        (define errno (start-connect! inst))
        (cond
          [errno
           (free-instance inst)
           errno]
          [else inst])])]))

;; start-connect! : Instance -> (U #f Nat)
;; Has the instance wait for a client, or returns an error number
(define (start-connect! inst)
  (define ok? (ConnectNamedPipe (instance-handle inst) (instance-overlapped inst)))
  (define errno (if ok? ERROR_IO_PENDING (saved-errno)))
  (cond
    [(eqv? errno ERROR_IO_PENDING)
     (set-instance-state! inst 'waiting)
     #f]
    [(or (eqv? errno ERROR_PIPE_CONNECTED)
         ;; connected and closed again; there can be something to read
         (eqv? errno ERROR_NO_DATA))
     (set-instance-state! inst 'connected)
     #f]
    [else errno]))

;; Frees everything but the pipe's handle
(define (free-instance-record inst)
  (define o (instance-overlapped inst))
  (when (eq? 'waiting (instance-state inst))
    ;; The system uses the record until the operation has ended
    (CancelIoEx (instance-handle inst) o)
    (GetOverlappedResult (instance-handle inst) o #t)
    (set-instance-state! inst 'connected))
  (CloseHandle (overlapped-event o))
  (free o))

(define (free-instance inst)
  (free-instance-record inst)
  (CloseHandle (instance-handle inst)))

;; instance-connected? : Instance -> Boolean
(define (instance-connected? inst)
  (cond
    [(eq? 'connected (instance-state inst)) #t]
    [(GetOverlappedResult (instance-handle inst) (instance-overlapped inst) #f)
     (set-instance-state! inst 'connected)
     #t]
    [else
     (define errno (saved-errno))
     (cond
       [(eqv? errno ERROR_IO_INCOMPLETE) #f]
       [(eqv? errno ERROR_OPERATION_ABORTED)
        ;; The system cancels an operation when the OS thread that
        ;; started it ends, which can be one of a place or a thread pool
        (if (start-connect! inst)
            (set-instance-state! inst 'connected) ; reading reports the problem
            (void))
        (eq? 'connected (instance-state inst))]
       [else
        (set-instance-state! inst 'connected)
        #t])]))

;; in atomic mode, listener not closed
(define (find-connected l)
  (for/first ([inst (in-list (named-pipe-listener-instances l))]
              #:when (instance-connected? inst))
    inst))

(define (register-wakeups l wakeups)
  (when wakeups
    (for ([inst (in-list (named-pipe-listener-instances l))])
      (unsafe-poll-ctx-fd-wakeup wakeups
                                 (overlapped-event (instance-overlapped inst))
                                 'read
                                 #f))))

;; refill! : Listener -> (U #f Nat)
;; Makes instances up to the listener's number; returns an error number
;; if none is left to connect to
(define (refill! l)
  (let loop ()
    (define insts (named-pipe-listener-instances l))
    (cond
      [(>= (length insts) (named-pipe-listener-backlog l)) #f]
      [else
       (define inst (make-instance (named-pipe-listener-name l)
                                   (named-pipe-listener-security l)
                                   #f))
       (cond
         [(instance? inst)
          (set-named-pipe-listener-instances! l (append insts (list inst)))
          (loop)]
         [(null? insts) inst]
         [else #f])])))

(define (named-pipe-listen name [backlog 4] #:access [access 'current-user])
  (define who 'named-pipe-listen)
  (check-available who)
  (unless (local-name? name)
    (raise-arguments-error who "cannot listen on another machine" "name" name))
  (define full (full-name name))
  (security-guard-check-file who (string->path full) '(read write))
  (call-as-atomic
   (lambda ()
     (define security (make-security who access))
     (define first-inst (make-instance full security #t))
     (unless (instance? first-inst)
       (free-security security)
       (error who "failed to make the pipe\n  name: ~e~a~a"
              name
              (errno-lines first-inst)
              (if (eqv? first-inst ERROR_ACCESS_DENIED)
                  "\n  the name can be in use by a program"
                  "")))
     (define l (named-pipe-listener full backlog security (list first-inst) #f))
     (refill! l)
     (set-named-pipe-listener-reg! l (register-custodian-shutdown l do-close-listener))
     l)))

(define (named-pipe-close-listener l)
  (call-as-atomic
   (lambda ()
     (define reg (named-pipe-listener-reg l))
     (when reg
       (unregister-custodian-shutdown l reg)
       (do-close-listener l)))))

;; in atomic mode
(define (do-close-listener l)
  (define insts (named-pipe-listener-instances l))
  (when insts
    (set-named-pipe-listener-instances! l #f)
    (set-named-pipe-listener-reg! l #f)
    (for-each free-instance insts)
    (free-security (named-pipe-listener-security l))))

;; ----------------------------------------

(struct accept-evt (who listener cust) ;; <: (Evt-of (-> (list Input-Port Output-Port)))
  #:property prop:evt
  (unsafe-poller (lambda (self wakeups) (accept-poll self wakeups))))

(define (named-pipe-accept l)
  (apply values ((sync (accept-evt 'named-pipe-accept l (current-custodian))))))

(define (named-pipe-accept-evt l)
  (wrap-evt (accept-evt 'named-pipe-accept-evt l (current-custodian))
            (lambda (r) (r))))

(define (accept-poll self wakeups)
  (define l (accept-evt-listener self))
  (define who (accept-evt-who self))
  (define cust (accept-evt-cust self))
  (define (fail . args)
    (values (list (lambda () (apply error who args))) #f))
  (cond
    [(not (named-pipe-listener-instances l))
     (fail "named pipe listener is closed")]
    [(custodian-shut-down? cust)
     (fail "the custodian has been shut down")]
    [(find-connected l)
     => (lambda (inst)
          (set-named-pipe-listener-instances!
           l
           (remq inst (named-pipe-listener-instances l)))
          (define errno (refill! l))
          (free-instance-record inst)
          (define h (instance-handle inst))
          (define r
            (with-handlers ([(lambda (e) #t)
                             (lambda (e)
                               (CloseHandle h)
                               (lambda () (raise e)))])
              (parameterize ([current-custodian cust])
                (define-values (in out)
                  (unsafe-file-descriptor->port h 'named-pipe '(read write overlapped)))
                (lambda () (list in out)))))
          (when errno
            ;; No client could connect any more, so don't wait for one
            (log-error "named-pipe: the listener is closed, because it cannot make another pipe~a"
                       (errno-lines errno))
            (let ([reg (named-pipe-listener-reg l)])
              (when reg (unregister-custodian-shutdown l reg)))
            (do-close-listener l))
          (values (list r) #f))]
    [else
     (register-wakeups l wakeups)
     (values #f self)]))
