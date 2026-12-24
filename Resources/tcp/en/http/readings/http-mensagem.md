## The request line

`method SP target SP version CRLF`. Three parts, two spaces, one CRLF.

The **method** states the intent. RFC 9110 defines eight, and RFC 5789 added `PATCH`:

- `GET` asks for a representation of the resource, and `HEAD` asks only for its headers.
- `POST` hands data to the resource to process: a form, a purchase order.
- `PUT` replaces the whole resource, `PATCH` changes part of it, `DELETE` removes it.
- `OPTIONS` asks what the server accepts, `TRACE` echoes the request back, `CONNECT` opens a tunnel (what a proxy does with HTTPS).

Two adjectives matter. A **safe** method changes nothing on the server: `GET`, `HEAD`, `OPTIONS`, and `TRACE`. An **idempotent** method can be repeated with no extra effect: the safe ones, plus `PUT` and `DELETE`. That is why a browser retries a failed `GET` without asking, but asks before submitting a form again.

The **target** is usually a path with a query, `/notes?tag=tcp`, the *origin-form*. A request to a proxy uses the full URL (`http://web/notes`), `CONNECT` uses `host:port`, and `OPTIONS` can use `*`, which means the whole server. Our parser accepts any non-empty target and leaves its interpretation to the application.

## The fields

After the request line comes one line per field. The name is a *token*: letters, digits, and a few symbols, with no spaces. The value comes after the colon, and the whitespace around it does not count. Names are case-insensitive, and a repeated field is equivalent to a comma-separated list. The well-known exception is `Set-Cookie`, in responses, which cannot be merged.

One field is mandatory in HTTP/1.1: `Host`. With it, a server on a single IP can serve several sites, because it knows which one was requested. RFC 9112 says to answer 400 to an HTTP/1.1 request without `Host`; our server leaves this rule out, because the tests are shorter without it, and it makes a good exercise for later.

Some fields that show up in almost every request:

- `User-Agent`: who is asking, `curl/8.7.1` or a browser.
- `Accept`: which response types are acceptable, `*/*` for any.
- `Content-Type` and `Content-Length`: the type and the size of the body, when there is one.

## When the parser is the trust boundary

A rule in RFC 9112, section 5.1, looks small: there can be no space between the field name and the colon, and the server must answer 400 to anyone who sends one. The reason is **request smuggling**.

Between the client and the application there is usually a reverse proxy, and both read the same byte stream. If the proxy reads `Content-Length : 40` as a field and the application ignores it, they disagree about where the body ends. The bytes the proxy thinks are body, the application reads as a second request, one that never went through the proxy's rules. That is how "smuggled" requests got around authentication in real systems.

The defense is to reject anything ambiguous instead of guessing. For the same reason, a request with both `Content-Length` and `Transfer-Encoding` should be treated as an error: the RFC still lets the server follow `Transfer-Encoding` alone, but it must close the connection after responding. Two different `Content-Length` values are always an error.

## The size of the body

RFC 9112, section 6.3, gives the order of the rules for finding where a request body ends:

- With `Transfer-Encoding: chunked`, the body is the sequence of chunks, and the last one has size zero.
- Otherwise, with `Content-Length`, the body has exactly that number of bytes.
- Otherwise, the request has no body.

There is no fourth option. Unlike a response, a request cannot say "read until I close": with no size and no chunked encoding, the body is empty. Our `RequestParser` implements the last two cases; a chunked `POST` from a browser is rare.
