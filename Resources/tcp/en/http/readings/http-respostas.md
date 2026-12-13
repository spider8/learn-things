## The status line

`HTTP/1.1 404 Not Found`: the version, the code, and a phrase. The phrase is there for whoever reads the traffic; the client decides everything from the code, and a server can send an empty phrase. The space before it is still mandatory, and that is why the `ResponseWriter` writes `HTTP/1.1 418 ` with the space at the end.

## The five classes

The first digit gives the class, and a client that does not know a specific code treats it as the `x00` of its class:

- **1xx, informational**: the real response is still on its way. `100 Continue` tells the client it can send the large body.
- **2xx, success**: `200 OK`, `201 Created` after a `POST` that created something, `204 No Content` when there is nothing to return.
- **3xx, redirection**: look somewhere else. `301` and `308` are permanent moves, `302` and `307` temporary ones, and `304 Not Modified` says the copy the client already has is still good.
- **4xx, client error**: `400 Bad Request`, `401` not authenticated, `403` forbidden, `404 Not Found`, `405` method not allowed, `413` body too large.
- **5xx, server error**: `500 Internal Server Error`, `502` and `504` when a server along the way failed or took too long, `503` when it is overloaded.

The split between 4xx and 5xx says who is at fault, and it changes what the client does. Repeating a 400 does not help; repeating a 503 after a while may work. `418 I'm a teapot` came from an April Fools' RFC (2324, about a protocol for coffee pots) and became so well known that RFC 9110 reserved it, so that nobody gives it another meaning.

## The type of the body

`Content-Type` says how to interpret the bytes, with a MIME type: `text/html`, `text/plain`, `application/json`, `image/png`. For text, a parameter gives the encoding: `text/html; charset=utf-8`. The client should not guess from the content, and the `X-Content-Type-Options: nosniff` header asks the browser not to even try.

## Where the response ends

A response has three ways to say where it ends, in the order of RFC 9112, section 6.3:

- `Transfer-Encoding: chunked`: the body ends at the zero-size chunk.
- `Content-Length`: the body has that number of bytes.
- Neither: the body runs until the server closes the connection.

Some responses never have a body, whatever the headers say: responses to a `HEAD`, and those with a 1xx, 204, or 304 code.

The last way, the oldest, comes from HTTP/0.9, and it has a flaw: a close caused by a network failure looks the same as a complete response. Our server sends `Content-Length` (or chunked) **and** closes, with `Connection: close`. That way the client knows the size and still has the FIN as a signal that nothing more is coming.

## Connections that stay open

Without `Connection: close`, HTTP/1.1 keeps the connection open after the response, waiting for the next request. That saves one handshake per request, which is a lot on a network with a 100 ms round trip. The price is that every response must say exactly where it ends, because the end of the connection is no longer a signal.

A client can send several requests without waiting for the responses, which is called *pipelining*, but the responses have to come back in the order of the requests. One slow response holds up all the ones behind it: *head-of-line blocking*. In practice, browsers opened up to six connections per server instead of using pipelining, and HTTP/2 was designed to solve this.
