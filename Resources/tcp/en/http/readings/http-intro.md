## Request and response

HTTP is a conversation in two turns. The client sends a **request**: what it wants (the method), from where (the target), and some details (the headers). The server sends a **response**: a code that says how it went, its own details, and, almost always, a body. After that the conversation is over. The server keeps nothing about the client between one request and the next; whatever needs to be remembered travels in the request itself, in a header or a cookie.

In HTTP/1.1, both turns are text anyone can read. This is what `curl -v` shows when it asks the server you are going to build for the home page (`>` is what went out, `<` what came back):

```console
> GET / HTTP/1.1
> Host: 192.168.7.10
> User-Agent: curl/8.7.1
> Accept: */*
>
< HTTP/1.1 200 OK
< content-length: 231
< connection: close
< content-type: text/html; charset=utf-8
<
<html> ...
```

Underneath, every line ends with two bytes, CR and LF (`\r\n`), and an empty line separates the headers from the body. Everything else in this part of the course grows out of that.

## Where HTTP lives

HTTP knows nothing about packets, losses, or routes. It assumes a channel that delivers bytes in order, without gaps, in both directions, and that channel is TCP. In the pocket network, ana's request becomes segments in the `TCPSender`, crosses r1, is put back together by web's `Reassembler`, and only then reaches the HTTP parser. The response takes the same path back.

This split is the reason a stack exists. Whoever writes the HTTP server does not have to think about retransmission, and whoever writes TCP does not have to know the bytes are a page. In the last checkpoint you connect the two halves: `HTTPConnection` reads from the `ByteStream` that TCP filled and writes to the one TCP will drain.

## From 0.9 to 3

HTTP was born in 1991, at CERN, with Tim Berners-Lee, and it fit in one line: `GET /page`, with no version and no headers. The response was plain HTML, ended by the server closing the connection. That version later became known as HTTP/0.9.

HTTP/1.0 (RFC 1945, 1996) added the version to the request line, the headers, the status codes, and `Content-Type`: it became possible to send images, not just text. HTTP/1.1 (RFC 2068 in 1997, redone as RFC 2616 in 1999) made `Host` mandatory, which allows several sites on the same IP. It also kept the connection open between requests by default and introduced chunked.

In 2014 RFC 2616 was split into six (7230 to 7235), and in 2022 everything was reorganized again: RFC 9110 describes the **semantics** (what a method is, what each code means, what each field is for), and RFC 9112 describes the **syntax** of HTTP/1.1, the bytes on the wire. HTTP/2 (RFC 9113) and HTTP/3 (RFC 9114) change only the syntax: a `GET` with `200 OK` means the same thing in all three versions.

## How to read the grammar

RFCs describe the format in ABNF, a notation for rules. This is the whole HTTP/1.1 message, from RFC 9112, section 2.1:

```text
HTTP-message   = start-line CRLF
                 *( field-line CRLF )
                 CRLF
                 [ message-body ]
```

`CRLF` is the pair `\r\n`; `SP` is a space. `*( ... )` means zero or more repetitions, and `[ ... ]` means optional. Read out loud: a start line, any number of field lines, an empty line, and maybe a body. The start line is either the request line or the status line, each with its own rule, and the checkpoints cite the section for each one.

```figure http-message-grammar
The rule next to the response that `curl` showed: the start line, three field lines, the empty line, and the body.
```

ABNF says what is valid, not what to do with what is invalid. That is in the surrounding text, with the words MUST, SHOULD, and MAY: "a server MUST respond with 400" is an order; "SHOULD" is a strong recommendation with exceptions. Those sentences are where the decisions behind the tests come from.

## What you will build

The sequence is inspired by the boot.dev course *Learn the HTTP Protocol in Go*, which builds an HTTP/1.1 server from scratch in Go. Here the server is in TypeScript and runs on the pocket network, on top of the TCP stack from the earlier checkpoints:

- **Request line**: `GET / HTTP/1.1`, found in a stream that may be incomplete.
- **Headers**: the `name: value` fields, with the rules that prevent attacks.
- **Whole request**: the state machine that puts it all together, and the body.
- **Response**: status line, default headers, and body, in order.
- **Chunked**: a body in chunks, for when the size is not known.
- **Server**: the connection that ties together the parser, the application, and TCP.

At the end, the **HTTP Client** screen sends requests from ana to web over the pocket network and shows the bytes going out and coming back, with your pieces or with the reference ones.
