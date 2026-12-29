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

## Codes people mix up

**301 and 302 versus 307 and 308.** All four say to go somewhere else. The difference is what happens to a `POST`: with the first two the client may turn it into a `GET`, and browsers do; with the last two it has to repeat the same method, with the same body. `303 See Other` says to fetch the result with `GET`, always. It is the right one after a form: reloading the page repeats the fetch, not the purchase.

**401 versus 403.** A 401 means "I do not know who you are", and it must carry a `WWW-Authenticate` saying how to introduce yourself. A 403 means "I understood, and you may not": sending the same credentials again changes nothing. A server that would rather not admit the resource exists answers 404.

**429 versus 503.** Both ask you to slow down. `429 Too Many Requests` is about you, who asked for too much; 503 is about the server, which cannot cope with anyone. A `Retry-After: 30` says how many seconds to wait, and a polite client obeys.

**304** only makes sense together with two fields, `ETag` and `If-None-Match`, and it is the subject of the next chapter.

## The type of the body

`Content-Type` says how to interpret the bytes, with a MIME type: `text/html`, `text/plain`, `application/json`, `image/png`. For text, a parameter gives the encoding: `text/html; charset=utf-8`. The client should not guess from the content, and the `X-Content-Type-Options: nosniff` header asks the browser not to even try.

## Where the response ends

A response has three ways to say where it ends, in the order of RFC 9112, section 6.3:

- `Transfer-Encoding: chunked`: the body ends at the zero-size chunk.
- `Content-Length`: the body has that number of bytes.
- Neither: the body runs until the server closes the connection.

Some responses never have a body, whatever the headers say: responses to a `HEAD`, and those with a 1xx, 204, or 304 code.

The last way, the oldest, comes from HTTP/0.9, and it has a flaw: a close caused by a network failure looks the same as a complete response.

```figure response-end
The same response, three ways to say where it ends. Drop the connection midway: only one of the three does not notice.
```

With `Content-Length`, the client knows that 5 of the 12 bytes are missing. With chunked, it knows something is missing, but not how much. With neither, it keeps half a page and thinks all is well. Our server sends `Content-Length` (or chunked) **and** closes, with `Connection: close`. That way the client knows the size and still has the FIN as a signal that nothing more is coming.

## Sending before knowing the size

`Content-Length` goes in the headers, before the body. A server that builds the page bit by bit, from a long query or from a file still being written, would have to hold it all in memory just to count it. **Chunked** solves this with one size per chunk, in hexadecimal, in front of each one:

```figure chunked-stream
Each chunk carries its size in hexadecimal up front; the zero-size one ends the body.
```

The cost is small. A 5-byte chunk spends 5 more (`5` and two CRLFs) and doubles in size; a 4,096-byte one spends 8 more (`1000` and the two CRLFs), which is 0.2%. That is why a server gathers what the application writes into chunks of a few KB. What it cannot do is go back: the 200 and the headers are already gone, and if the query fails halfway, all that is left is to close without the zero chunk.

## Connections that stay open

In our server each response closes the connection, and a page is made of many files. Do the math with a 42 ms round trip (the RTT) and 6 small files. Each one pays one round trip to open the connection and another to ask: 6 × 84 = **504 ms**, almost all of it waiting.

Without `Connection: close`, HTTP/1.1 keeps the connection open after the response. The handshake is paid once: 42 + 6 × 42 = **294 ms**. The price is that every response must say exactly where it ends, because the end of the connection is no longer a signal.

```figure keep-alive
The same resources, four ways of using connections. Raise the RTT or delay the first response and see who waits.
```

The client can send all six requests at once, without waiting for the responses. This is *pipelining*, and the total drops to 42 + 42 = **84 ms**. But the responses have to come back in the order of the requests. If the first takes 200 ms to be ready, the other five are ready at 84 and only arrive at 284: this is **head-of-line blocking**.

Pipelining was hardly ever used, for that reason and because many proxies along the way got the order wrong. Browsers did something else: they open up to six connections per server. That is also 84 ms, and the slow response holds up only its own connection. The cost lands on the other side: six handshakes, six connections in the server's memory, and six connections that start slowly, each one not knowing how much the network can take. HTTP/2 was designed to get both at once, and the chapter *Bytes, HTTP/2, and HTTP/3* shows how.

## Who closes, and when

An idle connection takes up memory, and the server will not wait forever: by default, Node and Apache close after 5 seconds without a request, and nginx after 75. Whoever is about to close says so with `Connection: close` in the last response.

One race remains. The server decides to close the idle connection at the same moment the client sends a request on it, and the two cross on the way. The client sees the connection drop with no response and does not know whether the request was read. It is the case from the previous chapter: the client repeats on its own what is idempotent, on a new connection, and does not repeat a `POST`.

The exercise HTTP 7 · Persistent connection is this connection. The hard part is telling the requests apart: what is left after one is the start of the next.

## Try it

Start a one-line server in a terminal:

```console
$ node -e "require('http').createServer((q, r) => r.end('hi from ' + q.url + '\n')).listen(8099)"
```

In another one, `curl` with two URLs on the same server uses a single connection, and `-v` tells you so (only the connection lines and the bodies are shown here):

```console
$ curl -sv http://127.0.0.1:8099/a http://127.0.0.1:8099/b
* Connected to 127.0.0.1 (127.0.0.1) port 8099
* Connection #0 to host 127.0.0.1 left intact
hi from /a
* Re-using existing http: connection with host 127.0.0.1
* Connection #0 to host 127.0.0.1 left intact
hi from /b
```

And `nc` does pipelining by hand: two requests stuck together in a single write, and the two responses come back in order. The first carries `Keep-Alive: timeout=5`, Node's deadline for an idle connection, and the second, `Connection: close`.

```console
$ printf 'GET /a HTTP/1.1\r\nHost: web\r\n\r\nGET /b HTTP/1.1\r\nHost: web\r\nConnection: close\r\n\r\n' | nc 127.0.0.1 8099
```
