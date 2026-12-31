import ctypes,os,sys
libc=ctypes.CDLL(None)
a=(ctypes.c_char_p*4)(sys.argv[1].encode(),b"-e",b"(begin (write (map (lambda (n) (cons n (environment-variables-ref (current-environment-variables) n))) (environment-variables-names (current-environment-variables)))) (newline))",None)
e=(ctypes.c_char_p*5)(b"HOME=/root",b"NOEQUALS",b"PATH=/bin",b"=weird",None)
libc.execve(sys.argv[1].encode(),a,e)
