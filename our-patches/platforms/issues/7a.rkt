#lang racket/base
(require ffi/unsafe ffi/unsafe/objc)
(import-class NSObject)
(define-objc-class T NSObject [a])
(define o (tell (tell T alloc) init))
(set-ivar! o a #f)
(get-ivar o a)
