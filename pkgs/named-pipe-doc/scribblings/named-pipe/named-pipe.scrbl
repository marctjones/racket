#lang scribble/manual
@(require (for-label racket/base
                     racket/contract
                     racket/named-pipe
                     racket/unix-socket))

@title[#:tag "named-pipe"]{Windows Named Pipes}

@defmodule[racket/named-pipe]

This library connects programs on one Windows machine by @deftech{named
pipes}, as the client or as the server. Many Windows programs use named
pipes for local connections, including Node.js. To connect two Racket
programs, consider @racketmodname[racket/unix-socket] instead, which
works in the same way on all platforms.

A named pipe has no way to end only one direction. The other side sees
the end of the input when both ports are closed, and a program cannot
close its output port and go on reading a reply whose end depends on
that. Protocols for pipes mark the end of a message in another way, such
as with a newline or a length.

@defthing[named-pipe-available? boolean?]{

Is @racket[#t] on Windows with Racket CS, and @racket[#f] otherwise. If
it is @racket[#f], the functions for connecting and listening raise an
exception.}

@defproc[(named-pipe-name? [v any/c]) boolean?]{

Returns @racket[#t] if @racket[v] is a string that names a pipe. The
name is either short, such as @racket["example"], or in full, such as
@racket["\\\\.\\pipe\\example"], which is the same pipe. The full
name can refer to another machine, as in
@racket["\\\\server\\pipe\\example"], but only for connecting. A
name cannot contain a slash.}

@defproc[(named-pipe-connect [name named-pipe-name?]
                             [#:timeout timeout (or/c #f (>=/c 0)) 10])
         (values input-port? output-port?)]{

Connects to a named pipe and returns the ports for communicating with
the server. The connection is closed when both ports are closed.

If a program listens at @racket[name], but has no free instance of the
pipe at the moment, then @racket[named-pipe-connect] tries again for up
to @racket[timeout] seconds, or forever if @racket[timeout] is
@racket[#f]. If no program listens at @racket[name], an exception is
raised at once.

The server can find out who the client is, but it cannot act with the
client's identity.}

@defproc[(named-pipe-listen [name named-pipe-name?]
                            [backlog (integer-in 1 200) 4]
                            [#:access access (or/c 'current-user 'everyone string?) 'current-user])
         named-pipe-listener?]{

Makes a named pipe and returns a listener that accepts connections to
it. An exception is raised if the pipe exists already, whichever program
made it. The name is free again when the listener and all accepted
connections are closed, or when the program ends.

The @racket[backlog] argument is the number of clients that can be
connected before they are accepted.

The @racket[access] argument determines who can connect:

@itemlist[

@item{@racket['current-user]: programs of the user who runs this one}

@item{@racket['everyone]: programs of every user of the machine; they
cannot add an instance to the pipe and pose as the server}

@item{a string: a security descriptor in the
@hyperlink["https://learn.microsoft.com/en-us/windows/win32/secauthz/security-descriptor-string-format"]{format of Windows}.
It should include the user who runs this program, since the listener needs access to
make further instances of the pipe.}

]

Connections from other machines are always refused.}

@defproc[(named-pipe-listener? [v any/c]) boolean?]{

Returns @racket[#t] if @racket[v] is a listener made by
@racket[named-pipe-listen], @racket[#f] otherwise.

A listener is a synchronizable event. It is ready when a client can be
accepted or when the listener is closed, and its synchronization result
is the listener itself.}

@defproc[(named-pipe-close-listener [listener named-pipe-listener?]) void?]{

Closes a listener. Connections that were accepted stay open, and clients
that were not accepted are disconnected.}

@defproc[(named-pipe-accept [listener named-pipe-listener?])
         (values input-port? output-port?)]{

Accepts a client connection, and waits for one if necessary.}

@defproc[(named-pipe-accept-evt [listener named-pipe-listener?]) evt?]{

Returns a synchronizable event that accepts a client connection. Its
synchronization result is a list of an input port and an output port.
The ports are managed by the custodian that is current when
@racket[named-pipe-accept-evt] is called.}
