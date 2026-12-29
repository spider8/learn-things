## What anyone on the path can see

Between ana and web there is a router, r1, and everything goes through it. In the pocket network you can open any frame on the screen and read the whole request: the path, the cookies, the password from a form. Whoever controls r1 reads the same thing, and on a real network there are several r1s: the coffee shop's Wi-Fi, the provider, every router in between.

Reading is the least of it. r1 can also **change** bytes. The TCP checksum does not stop it: it was made against faults, not against people, and whoever changes a byte recomputes the sum. And r1 can **pretend** to be web. The destination IP is just a number in the packet; whoever answers first with it is believed. On the local network you do not even have to be the router: answering other people's ARP requests is enough.

## Three guarantees

**TLS** is a layer between TCP and HTTP. HTTP writes the same bytes as always, TLS encrypts them and hands them to TCP, and the other side does the reverse. HTTPS is just that: HTTP, unchanged, inside TLS, on port 443. It gives one guarantee against each attack:

| Guarantee | What it means | Against |
|---|---|---|
| **Confidentiality** | only the two ends can read | an r1 that reads |
| **Integrity** | a changed byte is noticed, and the connection drops | an r1 that alters |
| **Authenticity** | it really is web on the other side | an r1 that pretends |

The first two need a key that only ana and web know. The third needs something else, and without it the first two are worth nothing: what good is a secret conversation with r1?

## Agreeing on a key in public

ana and web have never spoken, and everything they say goes through r1. Even so, they can end up with a number that r1 does not know. The trick is a sum that is easy to do and hard to undo, and it is called **Diffie-Hellman**.

Both use the same public numbers, here 5 and 23. ana draws a secret, 6, and sends 5⁶ mod 23 = **8**. web draws 15 and sends 5¹⁵ mod 23 = **19**. Now each one raises what it received to its own secret: ana computes 19⁶ mod 23 = **2**, and web computes 8¹⁵ mod 23 = **2**. It is the same number, because in both cases the sum is 5 to the power of 6 × 15.

```figure dh-exchange
Pick the secrets: both sides reach the same key, and r1 only sees the numbers in the middle go by.
```

r1 saw 5, 23, 8, and 19. To find the key, it has to work out which power of 5 gives 8. With numbers this size it tries them all; with the real ones, 256 bits on an elliptic curve, trying them all would take longer than the age of the universe. The secrets are drawn for each connection and thrown away at the end. So someone who recorded the conversation today and steals the server next year still cannot read it.

## Who is on the other side

One hole is left. r1 can do Diffie-Hellman with ana, in web's place, and another one with web, in ana's place. It ends up with both keys, reads everything, and passes it along. The sum does not say who it was done with.

That is what the **certificate** is for: a document that says "web's public key is this one", signed by a **certificate authority**, someone ana already trusts. The browser and the system come with a list of more than a hundred of them. There is almost always an intermediary: the authority signs its certificate, and it signs web's. That is the **chain**.

ana checks four things:

- the chain of signatures leads to an authority on the list;
- the name on the certificate is the one she asked for, and not another;
- today is within its dates;
- whoever sent the certificate has its private key: web signs the conversation so far (the `CertificateVerify`), and ana checks the signature with the public key from the certificate.

The certificate is public, and r1 can copy it. What it cannot do is sign with web's private key. If any check fails, the connection drops before the request goes out, and that is the warning page your browser shows. Clicking "continue anyway" gives up the third guarantee, and the other two along with it.

```figure tls-handshake
The handshake as all three see it. In TLS 1.3, after the `ServerHello`, r1 sees only sizes.
```

## Counting round trips

Security costs time before the first byte. With a 42 ms round trip:

| | Round trips | First byte |
|---|---|---|
| Plain **HTTP** | 2 | 84 ms |
| **TLS 1.2** | 4 | 168 ms |
| **TLS 1.3** | 3 | 126 ms |
| **QUIC** | 2 | 84 ms |
| **QUIC** with 0-RTT | 1 | 42 ms |

TLS 1.3 (RFC 9846) took one round trip off 1.2 with a bet: ana already sends her half of the key in the `ClientHello`, guessing the curve that web will pick. She is almost always right. When she is wrong, web asks for another, and the trip that was saved is paid after all. QUIC takes off one more, because it does the transport's handshake together with the TLS one.

The price is per new connection, so connections that stay open are worth even more with TLS. With six HTTP/1.1 connections there are six encrypted handshakes; with one HTTP/2 connection, one. The encryption itself weighs almost nothing: processors have instructions made for it.

The same conversation picks the version of HTTP. The `ClientHello` carries a list, the **ALPN** extension: `h2, http/1.1`. web answers with one of them, and HTTP/2 starts without spending a round trip to ask.

## What TLS does not hide

r1 still sees who ana is talking to (the IPs and the ports), when, and the size of each message. Sometimes the size alone is enough to tell which page was opened.

It usually sees the **name** of the site too. One IP serves many sites, and web has to know which certificate to send before there is a key; so the name goes in the clear in the `ClientHello`, in a field called SNI. An extension from 2026, ECH (RFC 9849), encrypts that part with a key the site publishes in DNS, and it is still little used.

Nor does the padlock say the site is honest. It says you are talking to the owner of that name. A scam site has a certificate, and its padlock looks like any other.

## Try it

`curl -v` shows the messages from the figure, in order (the rest of the output was cut):

```console
$ curl -v --http1.1 https://example.com/
* ALPN: curl offers http/1.1
* (304) (OUT), TLS handshake, Client hello (1):
* (304) (IN), TLS handshake, Server hello (2):
* (304) (IN), TLS handshake, Unknown (8):
* (304) (IN), TLS handshake, Certificate (11):
* (304) (IN), TLS handshake, CERT verify (15):
* (304) (IN), TLS handshake, Finished (20):
* (304) (OUT), TLS handshake, Finished (20):
* SSL connection using TLSv1.3 / AEAD-CHACHA20-POLY1305-SHA256 / [blank] / UNDEF
* ALPN: server accepted http/1.1
```

`Unknown (8)` is `EncryptedExtensions`, which this version of `curl` has no name for. To see the extra round trip in TLS 1.2, compare the times. The network here had a round trip of about 47 ms:

```console
$ curl -s --http1.1 -o /dev/null -w 'tcp %{time_connect}  tls %{time_appconnect}\n' https://example.com/
tcp 0.045587  tls 0.095167
$ curl -s --http1.1 --tls-max 1.2 -o /dev/null -w 'tcp %{time_connect}  tls %{time_appconnect}\n' https://example.com/
tcp 0.046535  tls 0.141308
```

And `https://expired.badssl.com` exists to show a refusal: the certificate has expired, and `curl` hangs up before sending the request.
