#lang info

(define collection 'multi)
(define version "1.0")
(define deps '("base"))
(define build-deps '("named-pipe-lib"
                     "rackunit-lib"))
(define pkg-desc "Tests for \"named-pipe-lib\"")
(define pkg-authors '(marctjones))

(define license
  '(Apache-2.0 OR MIT))
