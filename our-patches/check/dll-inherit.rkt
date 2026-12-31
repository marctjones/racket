#lang racket/base
;; Independent check (issue 431, for patch 450): does a child process inherit the effect of
;; SetDllDirectoryW("") in its parent? The child loads a DLL by bare name from its current directory.
(require ffi/unsafe racket/file racket/system racket/port)
(define k32 (ffi-lib "kernel32"))
(define SetDllDirectoryW (get-ffi-obj "SetDllDirectoryW" k32 (_fun _string/utf-16 -> _bool)))
(define dir (make-temporary-file "probe450~a" 'directory))
(copy-file "C:\\Windows\\System32\\winmm.dll" (build-path dir "probe450.dll"))
(define racket (find-system-path 'exec-file))
(define code
  (string-append
   "(require ffi/unsafe)"
   "(define L (get-ffi-obj \"LoadLibraryW\" (ffi-lib \"kernel32\") (_fun _string/utf-16 -> _pointer)))"
   "(display (if (L \"probe450.dll\") 'loaded 'not-found))"))
(define (child)
  (parameterize ([current-directory dir])
    (with-output-to-string (lambda () (system* racket "-l" "racket/base" "-e" code)))))
(printf "parent default: child ~a\n" (child))
(printf "SetDllDirectoryW(\"\") -> ~a\n" (SetDllDirectoryW ""))
(printf "parent set to \"\": child ~a\n" (child))
(printf "SetDllDirectoryW(NULL) -> ~a\n" (SetDllDirectoryW #f))
(printf "parent restored: child ~a\n" (child))
(delete-directory/files dir)
