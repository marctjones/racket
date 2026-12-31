#lang info

(define collection 'multi)
(define version "1.2")
(define deps '("unix-socket-lib" "unix-socket-doc"))
(define implies '("unix-socket-lib"))
(define pkg-desc "Unix domain sockets")
(define pkg-authors '(ryanc))

(define license
  '(Apache-2.0 OR MIT))
