;; FFI functions and constants for Windows named pipes (unsafe)
#lang racket/base
(require ffi/unsafe)
(provide (protect-out (all-defined-out)))

;; needs the 'overlapped mode of `unsafe-file-descriptor->port`
(define named-pipe-available?
  (and (eq? (system-type 'os) 'windows)
       (eq? (system-type 'vm) 'chez-scheme)))

(define kernel32 (and named-pipe-available? (ffi-lib "kernel32")))
(define advapi32 (and named-pipe-available? (ffi-lib "advapi32")))

(define-syntax-rule (define-win lib id type)
  (define id
    (if lib
        (get-ffi-obj 'id lib type)
        (lambda args (error 'id "not available")))))

;; ========================================
;; Types and constants

;; The error value INVALID_HANDLE_VALUE is all ones
(define _handle _intptr)
(define INVALID-HANDLE -1)

(define-cstruct _overlapped
  ([internal _intptr]
   [internal-high _intptr]
   [offset _uint32]
   [offset-high _uint32]
   [event _handle])
  #:malloc-mode 'raw)

(define-cstruct _security-attributes
  ([length _uint32]
   [descriptor _pointer]
   [inherit? _bool])
  #:malloc-mode 'raw)

(define PIPE_ACCESS_DUPLEX            #x00000003)
(define FILE_FLAG_OVERLAPPED          #x40000000)
(define FILE_FLAG_FIRST_PIPE_INSTANCE #x00080000)
(define PIPE_REJECT_REMOTE_CLIENTS    #x00000008) ; with byte type, byte mode and waiting as 0
(define PIPE_UNLIMITED_INSTANCES      255)

(define ERROR_ACCESS_DENIED     5)
(define ERROR_PIPE_BUSY         231)
(define ERROR_NO_DATA           232)
(define ERROR_PIPE_CONNECTED    535)
(define ERROR_OPERATION_ABORTED 995)
(define ERROR_IO_INCOMPLETE     996)
(define ERROR_IO_PENDING        997)

;; ========================================
;; System functions

(define-win kernel32 CreateNamedPipeW
  (_fun #:save-errno 'windows
        _string/utf-16 _uint32 _uint32 _uint32 _uint32 _uint32 _uint32
        _security-attributes-pointer
        -> _handle))

(define-win kernel32 ConnectNamedPipe
  (_fun #:save-errno 'windows _handle _overlapped-pointer -> _bool))

(define-win kernel32 GetOverlappedResult
  (_fun #:save-errno 'windows
        _handle _overlapped-pointer (n : (_ptr o _uint32)) _bool
        -> _bool))

(define-win kernel32 CancelIoEx
  (_fun _handle _overlapped-pointer -> _bool))

(define-win kernel32 CreateEventW
  (_fun #:save-errno 'windows
        (_pointer = #f) (manual-reset? : _bool) (initially-set? : _bool) (_pointer = #f)
        -> _handle))

(define-win kernel32 CloseHandle
  (_fun _handle -> _bool))

(define-win kernel32 GetCurrentProcess
  (_fun -> _handle))

(define-win kernel32 LocalFree
  (_fun _pointer -> _pointer))

(define-win kernel32 FormatMessageW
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
                (regexp-replace #px"\\s+$" (cast buf _pointer _string/utf-16) ""))))

(define-win advapi32 OpenProcessToken
  (_fun #:save-errno 'windows
        _handle _uint32 (token : (_ptr o _handle)) -> (ok? : _bool) -> (and ok? token)))

(define-win advapi32 GetTokenInformation
  (_fun #:save-errno 'windows
        _handle _int _pointer _uint32 (_ptr o _uint32) -> _bool))

(define-win advapi32 ConvertSidToStringSidW
  (_fun #:save-errno 'windows
        _pointer (str : (_ptr o _pointer)) -> (ok? : _bool) -> (and ok? str)))

(define-win advapi32 ConvertStringSecurityDescriptorToSecurityDescriptorW
  (_fun #:save-errno 'windows
        _string/utf-16 (_uint32 = 1) (sd : (_ptr o _pointer)) (_pointer = #f)
        -> (ok? : _bool) -> (and ok? sd)))

(define (errno-lines errno)
  (define msg (FormatMessageW errno))
  (format "\n  errno: ~a~a" errno (if msg (format "\n  error: ~a" msg) "")))

;; ========================================
;; Who may connect

;; -> String, such as "S-1-5-21-..."
(define (current-user-sid who)
  (define (fail)
    (error who "failed to find the current user~a" (errno-lines (saved-errno))))
  (define TOKEN_QUERY 8)
  (define TokenUser 1)
  (define token (or (OpenProcessToken (GetCurrentProcess) TOKEN_QUERY) (fail)))
  (define size 256) ; a SID has at most 68 bytes
  (define info (malloc size 'atomic-interior))
  (define ok? (GetTokenInformation token TokenUser info size))
  (define errno (saved-errno))
  (CloseHandle token)
  (unless ok?
    (saved-errno errno)
    (fail))
  ;; TOKEN_USER starts with a pointer to the SID, which is in the same block
  (define str (or (ConvertSidToStringSidW (ptr-ref info _pointer)) (fail)))
  (begin0
    ;; copies the characters
    (string-append (cast str _pointer _string/utf-16))
    (LocalFree str)))

;; access->sddl : Symbol (U 'current-user 'everyone String) -> String
(define (access->sddl who access)
  (define (own) (format "(A;;GA;;;~a)" (current-user-sid who)))
  (case access
    [(current-user) (string-append "D:P" (own))]
    [(everyone)
     ;; Reading and writing, but without FILE_CREATE_PIPE_INSTANCE, which
     ;; GENERIC_WRITE includes and which lets a program pose as the server
     (string-append "D:P(A;;0x12019b;;;WD)" (own))]
    [else access]))

;; The result needs `free-security-attributes`
(define (make-security who access)
  (define sddl (access->sddl who access))
  (define sd (ConvertStringSecurityDescriptorToSecurityDescriptorW sddl))
  (unless sd
    (error who "failed to use the description of who may connect\n  description: ~e~a"
           sddl (errno-lines (saved-errno))))
  (make-security-attributes (ctype-sizeof _security-attributes) sd #f))

(define (free-security sa)
  (LocalFree (security-attributes-descriptor sa))
  (free sa))
