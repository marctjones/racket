#lang racket/base
;; A switch that keeps this installation from downloading code, for builds that may not do so (Apple's
;; rules for iOS apps are one reason). With `code-download-disabled` as #t in the installation's
;; config.rktd, the package manager, the git client and the PLaneT resolver raise an exception before
;; any network access. It is in that file, and not a parameter or an environment variable, so that a
;; program can't turn it off. A config.rktd that can't be read, or that has anything but #t or #f there,
;; refuses downloads too.
(require racket/private/config)
(provide code-download-disabled?
         check-code-download-allowed!)

;; -> (or/c 'disabled 'unreadable #f)
(define (read-refusal)
  (with-handlers ([exn:fail? (lambda (e) 'unreadable)])
    (define dir (find-main-config))
    (define file (and dir (build-path dir "config.rktd")))
    (and file
         (file-exists? file)
         (let ([config (call-with-input-file* file
                         (lambda (in) (call-with-default-reading-parameterization (lambda () (read in)))))])
           (case (and (hash? config) (hash-ref config 'code-download-disabled #f))
             [(#t) 'disabled]
             [(#f) (if (hash? config) #f 'unreadable)]
             [else 'unreadable])))))

;; The answer from a file that was read is kept; a failure to read may pass (a sandbox, for example)
(define cached 'unknown)
(define (refusal)
  (when (memq cached '(unknown unreadable))
    (set! cached (read-refusal)))
  cached)

(define (code-download-disabled?)
  (and (refusal) #t))

;; who: symbol naming the refused operation
(define (check-code-download-allowed! who)
  (define why (refusal))
  (when why
    (raise (exn:fail (string-append
                      (symbol->string who)
                      (if (eq? why 'disabled)
                          ": packages cannot be downloaded: this installation's config.rktd forbids it"
                          ": packages cannot be downloaded: this installation's config.rktd can't be read, or its code-download-disabled is not #t or #f"))
                     (current-continuation-marks)))))
