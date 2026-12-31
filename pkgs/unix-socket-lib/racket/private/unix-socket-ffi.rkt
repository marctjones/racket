;; FFI functions, constants, and types for unix domain sockets (unsafe)
#lang racket/base
(require ffi/unsafe
         ffi/unsafe/define
         ffi/unsafe/port)
(provide (protect-out (all-defined-out)))

;; platform : (U 'bsd 'linux 'windows #f)
;; Data structures and constants differ between platforms.
;; Mac OS X and the BSDs I tried seem to have consistent definitions.
(define platform
  (case (system-type 'os)
    [(macosx) 'bsd]
    [(unix)
     (define sys (path->string (system-library-subpath #f)))
     (cond [(regexp-match? #rx"-linux$" sys) 'linux]
           [(regexp-match? #rx"bsd$" sys) 'bsd]
           [else #f])]
    ;; needs a correction of `ffi/unsafe/port` in Racket CS
    [(windows) (and (eq? (system-type 'vm) 'chez-scheme) 'windows)]
    [else #f]))

;; ========================================
;; Constants

;; linux: bits/socket.h; bsd/macosx: sys/socket.h
(define AF-UNIX 1)
(define SOCK-STREAM 1)

;; linux: sys/socket.h; bsd/macosx: sys/socket.h
(define SHUT_RD 0)
(define SHUT_WR 1)

;; linux: asm-generic/{errno-base,errno}.h; bsd/macosx: sys/errno.h
;; windows: winsock2.h, with WSA in front of each name; WSAEWOULDBLOCK for EINPROGRESS
(define EINTR           (case platform [(windows) 10004] [else 4]))
(define EAGAIN          (case platform [(linux) 11]  [(bsd) 35] [(windows) 10035]))
(define EWOULDBLOCK     EAGAIN)
(define EINPROGRESS     (case platform [(linux) 115] [(bsd) 36] [(windows) 10035]))
(define ENOTCONN        (case platform [(linux) 107] [(bsd) 57] [(windows) 10057]))
(define EADDRINUSE      (case platform [(linux) 98]  [(bsd) 48] [(windows) 10048]))

;; linux: asm-generic/fcntl.h; bsd/macosx: sys/fcntl.h
(define F_SETFL         4)
(define O_NONBLOCK      (case platform [(linux) #o4000] [(bsd) 4]))

;; linux: asm-generic/socket.h; bsd/macosx: sys/socket.h
(define SOL_SOCKET      (case platform [(linux) 1] [(bsd windows) #xFFFF]))
(define SO_ERROR        (case platform [(linux) 4] [(bsd windows) #x1007]))

;; linux: sys/un.h; bsd/macosx: sys/un.h; windows: afunix.h, where the
;; path must end with a NUL
(define UNIX-PATH-MAX   (case platform [(linux) 108] [(windows) 107] [else 104]))

;; linux: bits/sockaddr.h; bsd/macosx: sys/un.h
(define _sa_family (case platform [(linux windows) _ushort] [else _ubyte]))

;; linux: bits/types.h; bsd/macosx: i386/_types.h
(define _socklen_t _uint32)

(define-cstruct _linux_sockaddr_un
  ([sun_family _sa_family]
   [sun_path   (make-array-type _byte UNIX-PATH-MAX)]))

(define-cstruct _bsd_sockaddr_un
  ([sun_len    _ubyte]
   [sun_family _sa_family]
   [sun_path   (make-array-type _byte UNIX-PATH-MAX)]))

(define-cstruct _windows_sockaddr_un
  ([sun_family _sa_family]
   [sun_path   (make-array-type _byte (add1 UNIX-PATH-MAX))]))

(define _sockaddr_un-pointer
  (case platform
    [(linux)  _linux_sockaddr_un-pointer]
    [(bsd) _bsd_sockaddr_un-pointer]
    [(windows) _windows_sockaddr_un-pointer]
    [else     _pointer]))

(define (make-sockaddr path-bytes)
  (case platform
    [(linux)
     (make-linux_sockaddr_un AF-UNIX path-bytes)]
    [(bsd)
     (make-bsd_sockaddr_un (bytes-length path-bytes) AF-UNIX path-bytes)]
    [(windows)
     (make-windows_sockaddr_un
      AF-UNIX
      (bytes-append path-bytes
                    (make-bytes (- (add1 UNIX-PATH-MAX) (bytes-length path-bytes)) 0)))]))

;; ========================================
;; System functions

(define-ffi-definer define-libc
  (if (eq? platform 'windows) (ffi-lib "ws2_32") (ffi-lib #f))
  #:default-make-fail make-not-available)

;; WSAGetLastError and GetLastError get the same number
(define errno-kind (if (eq? platform 'windows) 'windows 'posix))

;; windows: SOCKET is unsigned, but its error value INVALID_SOCKET is all
;; ones, so it's -1 here, as for the other platforms
(define _socket (if (eq? platform 'windows) _intptr _int))

(define-libc c-socket
  (_fun #:save-errno errno-kind
        _int _int _int -> _socket)
  #:c-id socket)

(define-libc connect
  (_fun #:save-errno errno-kind
        _socket _sockaddr_un-pointer _int -> _int))

(define-libc bind
  (_fun #:save-errno errno-kind
        _socket _sockaddr_un-pointer _int -> _int))

(define-libc listen
  (_fun #:save-errno errno-kind
        _socket _int -> _int))

(define-libc c-accept
  (_fun #:save-errno errno-kind
        _socket (_pointer = #f) (_pointer = #f)
        -> _socket)
  #:c-id accept)

(define-libc c-close
  (_fun #:save-errno errno-kind
        _socket -> _int)
  #:c-id close)

(define-libc closesocket
  (_fun #:save-errno errno-kind
        _socket -> _int))

(define close (if (eq? platform 'windows) closesocket c-close))

(define-libc shutdown
  (_fun #:save-errno errno-kind
        _socket _int -> _int))

(define-libc fcntl
  (_fun #:save-errno 'posix
        #:varargs-after 2
        _int _int _int -> _int))

;; windows: winsock2.h
(define FIONBIO (- #x8004667E #x100000000))

(define-libc ioctlsocket
  (_fun #:save-errno errno-kind
        _socket _long (_ptr i _ulong) -> _int))

;; set-nonblocking! : Socket -> Boolean
(define (set-nonblocking! fd)
  (zero? (if (eq? platform 'windows)
             (ioctlsocket fd FIONBIO 1)
             (fcntl fd F_SETFL O_NONBLOCK))))

;; A socket is inherited by other programs that this one starts, unless
;; the system is told otherwise, and then stays open as long as they run
(define not-inherited
  (if (eq? platform 'windows)
      (let ([SetHandleInformation
             (get-ffi-obj "SetHandleInformation" (ffi-lib "kernel32")
                          (_fun _socket _uint32 _uint32 -> _bool))])
        (lambda (fd)
          (define HANDLE_FLAG_INHERIT 1)
          (unless (= fd -1)
            (let ([errno (saved-errno)])
              (SetHandleInformation fd HANDLE_FLAG_INHERIT 0)
              (saved-errno errno)))
          fd))
      (lambda (fd) fd)))

(define (socket family type protocol)
  (not-inherited (c-socket family type protocol)))

(define (accept fd)
  (not-inherited (c-accept fd)))

(define-libc getsockopt
  (_fun #:save-errno errno-kind
        _socket _int _int (value : (_ptr io _int) = 0) (len : (_ptr io _uint32) = (ctype-sizeof _int))
        -> (result : _int)
        -> (cond [(zero? result)
                   value]
                  [else
                   (error 'getsockopt "error~a" (errno-error-lines (saved-errno)))])))

(define strerror-name
  (case platform
    [(linux) "__xpg_strerror_r"]
    [else    "strerror_r"]))

(define strerror_r
  (get-ffi-obj strerror-name #f
               (_fun (errno) ::
                     (errno : _int)
                     (buf : _bytes = (make-bytes 1000))
                     (buf-len : _size = (bytes-length buf))
                     -> _void
                     -> (cast buf _bytes _string/locale))
               (lambda ()
                 (lambda (errno) #f))))

;; Windows has a separate function for the messages of the system
(define FormatMessageW
  (if (eq? platform 'windows)
      (get-ffi-obj "FormatMessageW" (ffi-lib "kernel32")
                   (_fun (errno) ::
                         (_uint32 = #x1200) ; FROM_SYSTEM, IGNORE_INSERTS
                         (_pointer = #f)
                         (errno : _uint32)
                         (_uint32 = 0)
                         (buf : _pointer = (malloc 2000 'atomic-interior))
                         (_uint32 = 1000)
                         (_pointer = #f)
                         -> (len : _uint32)
                         -> (and (positive? len)
                                 (regexp-replace #px"\\s+$"
                                                 (cast buf _pointer _string/utf-16)
                                                 ""))))
      (lambda (errno) #f)))

(define (errno-error-lines errno)
  (define err
    (if (eq? platform 'windows)
        (FormatMessageW errno)
        (strerror_r errno)))
  (format "\n  errno: ~a~a" errno (if err (format "\n  error: ~a" err) "")))


;; ========================================
;; Availability

(define unix-socket-available?
  (case platform
    [(#f) #f]
    [(windows)
     ;; Only a version of Windows that has this family can make a socket
     (define WSAStartup
       (get-ffi-obj "WSAStartup" (ffi-lib "ws2_32") (_fun _uint16 _pointer -> _int)))
     (and (zero? (WSAStartup #x0202 (malloc 1024 'atomic-interior)))
          (let ([fd (socket AF-UNIX SOCK-STREAM 0)])
            (and (not (negative? fd))
                 (begin
                   (close fd)
                   #t))))]
    [else #t]))

;; ========================================
;; Racket constants and functions

;; indirection to support testing; see below
(define (fd->evt fd mode)
  (unsafe-fd->evt fd mode #t))

;; ============================================================
;; Testing

;; The unix socket code is difficult to test completely, because there
;; are errors/conditions that the kernel may return that are
;; infeasible to deliberately provoke. So optionally replace certain
;; system calls here with mock versions just for testing.

;; An alternative would be to use units; that would allow testing with
;; the mocked system calls without editing the source, but I don't
;; want the overhead of units :/

(when #f
  ;; -- mock for connect returning EINPROGRESS
  (let ([real-connect connect]
        [real-fd->evt fd->evt])
    ;; connecting-fds : hash[nat => #t]
    (define connecting-fds (make-hash))
    (set! connect
          (lambda (s addr len)
            (define r (real-connect s addr len))
            (cond [(zero? r)
                   (hash-set! connecting-fds s #t)
                   (saved-errno EINPROGRESS)
                   (eprintf "** mock connect: setting EINPROGRESS\n")
                   -1]
                  [else r])))
    (set! fd->evt
          (lambda (fd kind)
            (cond [(and (eq? kind 'write)
                        (hash-ref connecting-fds fd #f))
                   (define sema (make-semaphore))
                   (eprintf "** mock fd_to_sema: creating semaphore\n")
                   (thread (lambda ()
                             (sleep 1)
                             (eprintf "** mock fd_to_sema: posting to semaphore\n")
                             (semaphore-post sema)))
                   (hash-remove! connecting-fds fd)
                   sema]
                  [else
                   (real-fd->evt fd kind)])))))

;; mock for accept returning EWOULDBLOCK/EAGAIN no longer works,
;; probably because doesn't intercept unsafe-poll-ctx-fd-wakeup
(when #f
  ;; - mock for accept returning EWOULDBLOCK/EAGAIN
  (let ([real-accept accept]
        [real-fd->evt fd->evt])
    ;; accepting-fds : hash[nat => #t]
    (define accepting-fds (make-hash))
    (set! accept
          (lambda (s)
            (cond [(hash-ref accepting-fds s #f)
                   (hash-remove! accepting-fds s)
                   (real-accept s)]
                  [else
                   (eprintf "** mock accept: setting EWOULDBLOCK\n")
                   (hash-set! accepting-fds s #t)
                   (saved-errno EWOULDBLOCK)
                   -1])))
    (set! fd->evt
          (lambda (fd kind)
            (cond [(and (eq? kind 'read)
                        (hash-ref accepting-fds fd #f))
                   (define sema (make-semaphore))
                   (eprintf "** mock fd_to_sema: creating semaphore\n")
                   (thread (lambda ()
                             (sleep 1)
                             (eprintf "** mock fd_to_sema: posting to semaphore\n")
                             (semaphore-post sema)))
                   sema]
                  [else
                   (real-fd->evt fd kind)])))))
