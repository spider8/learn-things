## Not asking again

A site's home page uses a 48 KB style sheet. You open ten pages, and the file is the same on all ten. Fetching it every time costs 480 KB and ten round trips, to receive bytes the browser already had.

A **cache** is a stored copy of a response, with a deadline. The server sets the deadline, in the `Cache-Control` field: `max-age=60` says the response is good for 60 seconds. While the copy's age is below that, it is **fresh**, and the browser uses it without sending anything over the network. After that, it is **stale**.

If the server sets no deadline, the cache may make one up. RFC 9111, section 4.2.2, suggests a tenth of the time since the file last changed. That is where the site that "won't update" comes from: nobody said how long the copy was good for.

## Asking without downloading

A stale copy does not go in the trash, because most of the time the file is still the same. It is enough to ask. Along with the response, the server sends a **tag** for the version, the `ETag`, usually a hash of the content. The browser keeps the tag and, when the copy goes stale, makes a **conditional request**: `If-None-Match: "v1"`, or "send it, unless it is still v1".

```figure conditional-get
Move the clock and ask again: fresh never leaves, stale asks, changed downloads.
```

If nothing changed, back comes a `304 Not Modified`: 68 bytes of headers and no body, instead of 48,105. The deadline starts over. If it changed, back comes an ordinary 200 with the new version. A 304 saves bytes, not the round trip: on a network with a 200 ms RTT, asking about ten files still takes a while.

## The words in Cache-Control

- `max-age=60`: good for 60 seconds.
- `no-cache`: it may be stored, but **always** ask before using it. The name is misleading.
- `no-store`: do not store it. This is the one for a bank statement.
- `private`: only the browser may store it; a cache along the way, shared by many people, may not.

Forgetting `private` is one of the most expensive mistakes there is. Between the clients and the server there is often a shared cache, a CDN. If the "My account" page goes out saying it may be stored, the CDN stores the one for whoever asked first and hands it to everyone else.

A cache finds the copy by its URL. When the same URL has more than one possible response, such as a compressed version and a plain one, the server says so with `Vary: Accept-Encoding`: that request field becomes part of the key too.

## A one-year deadline

A short deadline spends requests; a long one shows an old version. The figure shows the problem: after you publish, nobody tells the browsers, and the old copy stays fresh until it goes stale.

The way out is to change the name instead of the file. The file is called `app.3f9a1c.css`, with a hash of the content in its name, and goes out with `Cache-Control: max-age=31536000, immutable`: one year, and no asking even when the page is reloaded (RFC 8246). A new version is another name, which no cache has. Only the HTML, which points to the names, has to be checked every time, and it goes out with `no-cache`.

## Cookies: remembering who it is

The protocol has no memory, and a cookie is the way to give it one: the server sends a value once, and the browser returns it on every request that follows. The server writes `Set-Cookie: sid=8f2c`, and from then on every request to that site carries `Cookie: sid=8f2c`. The cart and the login stay on the server; `sid` is only the key to them. That is why someone who steals the cookie gets into the account without needing the password.

Three attributes close three paths to that theft:

| Attribute | What it prevents |
|---|---|
| `Secure` | the cookie traveling in the clear, over HTTP without TLS |
| `HttpOnly` | a script injected into the page reading the cookie |
| `SameSite=Lax` | another site submitting a form in your name, with your cookie attached (CSRF) |

A session cookie goes out with all three: `Set-Cookie: sid=8f2c; Secure; HttpOnly; SameSite=Lax; Path=/`. The first two are in RFC 6265. `SameSite` came later, browsers already follow it, and some treat a cookie that says nothing as `Lax`.

The cookie goes on **every** request, even the one for an image. A 1 KB cookie on a page with 60 files is 60 KB of upload that nobody sees. That is one more reason to keep things on the server and send only the key.

## Try it

`curl` can keep a tag and check it. The first fetch downloads the text of the RFC on caching; the second asks and downloads nothing:

```console
$ U=https://www.rfc-editor.org/rfc/rfc9111.txt
$ curl -s --etag-save tag.txt -o rfc.txt -w '%{http_code} %{size_download}\n' $U
200 84477
$ curl -s --etag-compare tag.txt -o rfc2.txt -w '%{http_code} %{size_download}\n' $U
304 0
```

In a browser, open the developer tools on the network tab and reload a page: the 304s and the "from cache" entries are this chapter happening.
