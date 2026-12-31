#lang racket/base
;; Shared by the TLS tests: a certificate made for these tests, for good.example, and a server on this machine
(require openssl racket/file racket/tcp)
(provide cert-file key-file dir connect cleanup)
(define cert #<<END
-----BEGIN CERTIFICATE-----
MIIDKjCCAhKgAwIBAgIUcc8guwxALBqzoeotoRRDlOxEbfEwDQYJKoZIhvcNAQEL
BQAwFzEVMBMGA1UEAwwMZ29vZC5leGFtcGxlMCAXDTI2MTIzMTEyNDEzNVoYDzIx
MjYxMjA3MTI0MTM1WjAXMRUwEwYDVQQDDAxnb29kLmV4YW1wbGUwggEiMA0GCSqG
SIb3DQEBAQUAA4IBDwAwggEKAoIBAQCLWfloTprU0xF5sCYUbgqrPNHy899yDHfd
yRy8Qsgd0JzPPyQrbYOdU0xe/is3b5o9mK6ACmXs7iB6JXDi6GZgdfXc9zATwAoT
/SVnS1/ClKX4vMdlGHAk1zS/YzddVz4saPsjKpxHVIs0pHNYeI0juIvprVB5zVtH
6T+WwnOR4cHgirXidvNn4CtH6XQyZD0i0p/LVN6YELq4/x1JnQQuaGKA13KVGQwO
TbhFcHTuHAuDDxce6r7s3AvEHKg8WPFwFOJxojWc+t2h+B9cbp5Vv3S9f0QMt0xw
yOo+tBQlUtZaymsUDV6NrEALjYKa9wxKCnUMEHYXZ7SoNbzWBsTvAgMBAAGjbDBq
MB0GA1UdDgQWBBQ0qx7L04pfcqKFQ5slYgJfyn7qHjAfBgNVHSMEGDAWgBQ0qx7L
04pfcqKFQ5slYgJfyn7qHjAPBgNVHRMBAf8EBTADAQH/MBcGA1UdEQQQMA6CDGdv
b2QuZXhhbXBsZTANBgkqhkiG9w0BAQsFAAOCAQEAeVvJ8suteiLMr9su+Ik2agbp
3Peg9Ej0upvph3WVZ9rPtDtZkuNxT9xh/EEXru3YDq82VhMBLz1W4W2QFauCZ/pA
zTrZk8dT5/w6ixG3B7jXdTsCWcawXD+uICJ/bvOKVK+aZ2+oWOSnaAdXQtJ7v1ea
X4LZaDQhFlukfbb3xKIt67OzOmXq4aRSk9cxiDqoWpowjm5d9a8ivGkFNsoog1lL
0052DVE5vTZT5C55VdTP2ZV50zUjZFyaV+ZIsCFch7yimMPVWFbQZppJOTQiAEP4
t5qEoTtw0WoCQbuU24Na3jdTPwl0pa+feavOYETrdQcXfS66fj/RrZO7VBYB4Q==
-----END CERTIFICATE-----
END
  )
(define key #<<END
-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCLWfloTprU0xF5
sCYUbgqrPNHy899yDHfdyRy8Qsgd0JzPPyQrbYOdU0xe/is3b5o9mK6ACmXs7iB6
JXDi6GZgdfXc9zATwAoT/SVnS1/ClKX4vMdlGHAk1zS/YzddVz4saPsjKpxHVIs0
pHNYeI0juIvprVB5zVtH6T+WwnOR4cHgirXidvNn4CtH6XQyZD0i0p/LVN6YELq4
/x1JnQQuaGKA13KVGQwOTbhFcHTuHAuDDxce6r7s3AvEHKg8WPFwFOJxojWc+t2h
+B9cbp5Vv3S9f0QMt0xwyOo+tBQlUtZaymsUDV6NrEALjYKa9wxKCnUMEHYXZ7So
NbzWBsTvAgMBAAECggEACoQXXTa+r8bfL7wKSPUQ8GEzms5VPhRmIKI3p+wGPAcX
06VOg8nM6od0YPV0qhyi8CO12iBuwVWAX+y0EHuR65TwoTnfh+4Fv1fAMIOwo0zN
GvCWv4X7mIbLtTxghjZk5mcPD1VSMSkrzs+GNiv1bWJU30/endfQcU8kfFUKRvzn
kU1aPmRilcMi2o6egsXNMEh9e1VCGitEM09++9bId1IltRgIYPMrPSCZFBmANFee
FLVuKxLojysm02yNmVNJzhO8ED13gk4IKikC4KrMO3sOu60Jn7+jPXxLsdxPrqO1
BbqUNe8Z2QkwfTwO+tkjafJZRmFUc922tGRQPQrU6QKBgQDCjJOGJB85n9Ho3XO4
8050+SXA6Gle1HOKX4rtRpdJP0zn3KkdqvCqDaVMWkihysPGpIWaQY6g1Q/0BoYH
ToRgBoCwuqsh7/Kxa+z35i96z5NZb2jiucbJ+WaGJXQUvATMGJWrp/OeRDMZIE7w
OcIy5u3jyvaK7UrSm9KUF7tPXQKBgQC3XhA6gY7n3BXAGAMknVQSSEQq1MSIrf4j
XJey2ZtyL2HA+VxpDRqEmV2dNk1NZFVL8aDSXhJo1YEkFP7giL5513FVYV/SlnhR
VQXfVsHg9dxYy5+R2o+X9Wpez46hnsozhneGRGZe8v5TtL6jahYSSXeJgQOMcj5u
GE8cmGI8uwKBgDnP8mrTQyApmQQdAq18R91EyG5J4j4W3frJp4wZBQ30LJNeJDc3
u+qcwXkt/xVtHr5h133ea1bp2aLHaX60W2v5orZh0kb0eec1TibglU1mb8AM9lsh
n6wXW9sTOCqNMNPBnoBzGVb3p0OZMTv7vfTIYPrnLlpcZ3asbWgqoTPVAoGAGajl
FnrY16NZu9bgYbhOcnyAZYn+sq2+eY5UgCepdBIjWNDMWLsHsfSQQBbAPItE0GrQ
uX+GjfsKplT10c/w77XxWyRUN3DtB1yhhL5sRSHCov5jpxJxs68ZIoljCUTiQNGZ
WkWqGbFhW69YWh/XVNnJC4ntSDMYf2mRcIv2e08CgYEAjSFeaZiNu4DZe4PsYw9w
Z8q+efBBUcuISKD6y2Hq5FB3zx86VmJhl2RcuqtoetonA2pVvevaA2HaIA8hyoq8
vwJ/igH5RGIBLLk0muTMEyotiZyxcmZk1M6U6WxFF6X6oT6k1sM+dcUeEsHDv7aa
/jRwDUVg32krQPkkMwDnuQE=
-----END PRIVATE KEY-----
END
  )
(define dir (make-temporary-file "tls~a" 'directory))
(define cert-file (build-path dir "cert.pem"))
(define key-file (build-path dir "key.pem"))
(display-to-file (string-append cert "\n") cert-file)
(display-to-file (string-append key "\n") key-file)
(define server-ctx (ssl-make-server-context 'auto))
(ssl-load-certificate-chain! server-ctx cert-file)
(ssl-load-private-key! server-ctx key-file)
;; -> input and output port of the client, and the server's ports, or raises
(define (connect ctx host)
  (define l (tcp-listen 0 5 #t "127.0.0.1"))
  (define-values (h port h2 p2) (tcp-addresses l #t))
  (define server #f)
  (define t (thread (lambda ()
                      (define-values (i o) (tcp-accept l))
                      (tcp-close l)
                      (with-handlers ([exn:fail? void])
                        (define-values (si so) (ports->ssl-ports i o #:mode 'accept #:context server-ctx #:close-original? #t))
                        (set! server (list si so))))))
  (define-values (ci co) (tcp-connect "127.0.0.1" port))
  (define-values (i o)
    (with-handlers ([exn:fail? (lambda (e) (close-input-port ci) (close-output-port co) (raise e))])
      (ports->ssl-ports ci co #:mode 'connect #:context ctx #:hostname host #:close-original? #t)))
  (thread-wait t)
  (values i o (car server) (cadr server)))
(define (cleanup) (delete-directory/files dir))
