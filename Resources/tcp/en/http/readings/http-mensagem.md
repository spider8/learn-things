## The request line

`method SP target SP version CRLF`. Three parts, two spaces, one CRLF.

The **method** states the intent. RFC 9110 defines eight, and RFC 5789 added `PATCH`:

- `GET` asks for a representation of the resource, and `HEAD` asks only for its headers.
- `POST` hands data to the resource to process: a form, a purchase order.
- `PUT` replaces the whole resource, `PATCH` changes part of it, `DELETE` removes it.
- `OPTIONS` asks what the server accepts, `TRACE` echoes the request back, `CONNECT` opens a tunnel (what a proxy does with HTTPS).

Two adjectives matter. A **safe** method asks for no change on the server: `GET`, `HEAD`, `OPTIONS`, and `TRACE`. An **idempotent** method can be repeated with no extra effect: the safe ones, plus `PUT` and `DELETE`. The next section shows why that matters.

The **target** is usually a path with a query, `/notes?tag=tcp`, the *origin-form*. A request to a proxy uses the full URL (`http://web/notes`), `CONNECT` uses `host:port`, and `OPTIONS` can use `*`, which means the whole server. Our parser accepts any non-empty target and leaves its interpretation to the application.

## When the response never comes

ana sends `POST /orders` and the connection drops before the response. There are two possible stories: the `POST` was lost on the way, or web recorded the order and it was the response that got lost. From where ana stands, they look the same. TCP does not help: an ack says that the bytes reached the machine, not that the application did anything with them.

```figure lost-response
The same lost response, with three requests. Only one of them buys twice when ana tries again.
```

With an idempotent method, ana repeats without fear: the second `PUT` leaves everything as the first one did. The word is about the **effect**, not the response: the second `DELETE` may return 404, and the resource is just as gone. That is why a browser retries a failed `GET` on its own and asks before submitting a form again.

For a `POST` that must not happen twice, such as a payment, APIs ask for an **idempotency key**: a random number picked by the client, the same in every retry. The server keeps the response for each key and, if it sees the key again, returns the one it kept. The guarantee comes from the server, not from HTTP, which has no such field.

## The fields

After the request line comes one line per field. The name is a *token*: letters, digits, and a few symbols, with no spaces. The value comes after the colon, and the whitespace around it does not count. Names are case-insensitive, and a repeated field is equivalent to a comma-separated list. The well-known exception is `Set-Cookie`, in responses, which cannot be merged: its value already has a comma, in the date of `Expires=Wed, 09 Jun 2027 10:18:14 GMT`.

One field is mandatory in HTTP/1.1: `Host`. With it, a server on a single IP can serve several sites, because it knows which one was requested. RFC 9112 says to answer 400 to an HTTP/1.1 request without `Host`; the server in checkpoint 6 leaves this rule out, to keep the tests short, and the connection in checkpoint 7 enforces it.

Some fields that show up in almost every request:

- `User-Agent`: who is asking, `curl/8.7.1` or a browser.
- `Accept`: which response types are acceptable, `*/*` for any.
- `Content-Type` and `Content-Length`: the type and the size of the body, when there is one.

## When the parser is the trust boundary

A rule in RFC 9112, section 5.1, looks small: there can be no space between the field name and the colon, and the server must answer 400 to anyone who sends one. The reason is **request smuggling**.

Between the client and the application there is usually a reverse proxy, and both read the same byte stream. The proxy sends the requests of many clients to the application over **one** connection, one behind the other. If the two disagree about where a body ends, the bytes the proxy thinks are body, the application reads as the start of another request, one that never went through the proxy's rules. That is how "smuggled" requests got around authentication in real systems.

The classic example sends two sizes at once. By `Content-Length: 29`, the body is 29 bytes. By `Transfer-Encoding: chunked`, it ends at the zero-size chunk, which is the first 5. The difference, 24 bytes, is the start of a `GET /admin`:

```figure request-smuggling
The same bytes, read by two programs. When they disagree on where the body ends, what is left over is a request nobody checked.
```

The last smuggled line, `X: `, has no CRLF on purpose. The next request on that connection belongs to another client, and its first line sticks there and becomes the value of some field. The rest of that client's headers, cookie included, now count for the `GET /admin`.

Neither program is broken on its own; what is broken is that they disagree. That is why the defense is to reject anything ambiguous instead of guessing. A request with both fields should be treated as an error: the RFC still lets the server follow `Transfer-Encoding` alone, but it must close the connection after responding. Two different `Content-Length` values are always an error.

The same family has an attack in the other direction. If the application copies text from the user into a header, and the text carries a CRLF, whatever follows becomes another header, or a whole response: this is *response splitting*. RFC 9110, section 5.5, says to reject CR, LF, and NUL in a value, or to replace each one with a space. Our pieces do not make that check; a real server does, both when reading and when writing.

## The size of the body

RFC 9112, section 6.3, gives the order of the rules for finding where a request body ends:

- With `Transfer-Encoding: chunked`, the body is the sequence of chunks, and the last one has size zero.
- Otherwise, with `Content-Length`, the body has exactly that number of bytes.
- Otherwise, the request has no body.

There is no fourth option. Unlike a response, a request cannot say "read until I close": with no size and no chunked encoding, the body is empty. Responses have one question before these and one more way out at the end, and the next chapter covers them:

```figure body-length
Where the body ends: turn headers on and follow the decision. Only a response may end when the connection closes.
```

The order matters. Someone who looked at `Content-Length` first would read 29 bytes where the rule says to stop at the fifth, which is the disagreement from the previous section. Our `RequestParser` implements the last two cases; a chunked `POST` from a browser is rare, and the connection in checkpoint 7 refuses it.
