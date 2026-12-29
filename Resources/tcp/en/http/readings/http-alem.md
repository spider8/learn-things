## Characters are not bytes

Throughout this course, one character of a string counts as one byte. For the TCP stack that is enough; for HTTP, which carries text in any language, the difference matters. `Content-Length` counts **bytes**, and the UTF-8 encoding uses one to four bytes per character:

```figure utf8-bytes
Type: each character becomes 1 to 4 bytes in UTF-8. `Content-Length` counts bytes, not characters.
```

The first byte says how many are coming: it starts with `0` if it is alone, `110` if there are two, `1110` if there are three, `11110` if there are four. The ones after it start with `10`. So a reader who lands in the middle of a text can tell whether it is at the start of a character, and ASCII text is the same in both worlds.

web's `GET /` page is plain ASCII in English, but its Portuguese version has accents. Either way, the server encodes the text to UTF-8 before measuring it, and only then writes `Content-Length`. The common mistake is to measure with the language's `length`. In JavaScript, `'<p>Grüße aus Köln</p>'.length` is 21, and on the wire it is 24 bytes. A Node server that sent 21 as the `Content-Length` delivered this to `curl`:

```console
$ curl -s http://127.0.0.1:8098/
<p>Grüße aus Köln<
```

Three bytes are missing at the end, one for each letter outside ASCII. On an ASCII-only page the mistake never shows. The `charset=utf-8` in `Content-Type` tells the client how to go back, from bytes to characters.

## Binary files

To HTTP, a PNG is the same as a page: bytes with a `Content-Type` and a length. The body can hold any byte value, including zero, and any number of CRLFs, because nobody looks for lines inside it. That is why the body is measured, not delimited.

The signature at the start of every PNG shows what used to happen when something treated binary data as text:

```figure png-signature
The eight bytes that open every PNG, and how they arrive after each conversion: the byte that changed gives the damage away.
```

The `89` detects a channel that cleared the eighth bit. The CR LF detects a line-ending conversion from Windows to Unix, and the lone LF detects the conversion in the other direction. The `1A`, Ctrl-Z, made the command line of old PCs stop right there when it displayed the file. A file that went through one of those conversions arrives with a broken signature and is rejected at once. In the **GET /globe.png** scenario, the 150 bytes of an image cross the pocket network, and the HTTP Client screen draws the image that arrived.

A video goes out the same way, with the same code. The size changes; the idea does not.

## HTTP/2: the same meaning in frames

The chapter *Responses and status* ended in a deadlock: one connection saves handshakes, but a slow response holds up the others; six connections keep the responses apart, but cost six times as much. The trouble is that in HTTP/1.1 nothing in the bytes says which response they belong to. The order is the only clue.

HTTP/2 (RFC 9113) puts that information on the wire. It does not touch methods, codes, or fields, only the format. The message becomes binary **frames**, and each frame starts with 9 bytes: the length (3), the type (1), the flags (1), and the number of the **stream** it belongs to (4). `00 00 05 00 01 00 00 00 03` means: 5 bytes of content, type `DATA`, last frame of the stream, stream 3. Each request and response pair is one stream, and the ones the client opens have odd numbers.

```figure h2-multiplexing
Three responses on one connection. In HTTP/2 each frame says which stream it belongs to, and the streams interleave.
```

With the html delayed, the css no longer waits for it. The number of frames is the same on both wires: HTTP/2 does not send less, it sends in a different order. The price is 9 bytes per frame, and a frame carries up to 16,384 bytes of content, unless the other side accepts more.

Sharing a connection brings back problems that TCP had already solved, one floor up. The receiver may be ready for the css and have no room for a video. So each stream has its own window, which starts at 65,535 bytes, and the connection has another one, covering all of them. It is the flow control from the chapter on loss, done again with `WINDOW_UPDATE` frames. And the sender has to choose which stream goes first: the client gives each request an urgency (RFC 9218), and the "css is urgent" switch in the figure shows the effect.

Headers changed too. In HTTP/1.1, a 120-byte `User-Agent` goes out whole on every request. HTTP/2 compresses headers with **HPACK**: a fixed table with 61 common fields and another that grows with what has gone by. A repeated field becomes a number, almost always one byte long. The table belongs to the connection, so both sides have to see it change in the same order. In practice, browsers only use HTTP/2 over TLS, so it almost always shows up encrypted.

## HTTP/3: replacing TCP

One kind of blocking remained, out of HTTP/2's reach. The frames have streams, but TCP does not know that: to TCP it is all one line of bytes. If a segment is lost, the `Reassembler` holds back everything that came after it until the retransmission arrives, including frames from streams that had nothing to do with the loss.

```figure hol-blocking
Lose a packet. With TCP, everything after it waits; with QUIC, only its own stream does.
```

A single order is exactly what TCP promises, and here it is what gets in the way. With six HTTP/1.1 connections, one loss stopped one response out of six; with one HTTP/2 connection, it stops all of them. On a bad network, the newer version could be the slower one.

HTTP/3 (RFC 9114) runs over **QUIC** (RFC 9000), which runs over UDP. QUIC rebuilds what TCP did: acknowledgment, retransmission, flow control, and congestion control. But the order is per stream. Here is what it changes along the way:

- **The number belongs to the packet, and it never repeats.** Lost data goes out again in a packet with a new number, and its position is inside, in the `STREAM` frame: stream and offset. In TCP, without the timestamp option, the ack for a repeated segment does not say which of the two copies it answers, so it cannot be used to measure the RTT. In QUIC that doubt does not exist.
- **There is a single handshake.** TLS 1.3 comes inside the protocol, and the connection and the encryption are ready in the same round trip. The request goes out in the next one.
- **The connection has an identifier.** In TCP it is the two IPs and the two ports, and moving from Wi-Fi to 4G changes one of them and drops it. In QUIC it is a number agreed on by both sides, and it picks up where it left off.

For a server visited before there is a shortcut, **0-RTT**: the client keeps a key from last time and sends the request in the very first packet. That packet can be copied along the way and sent again, and a site with many servers cannot guarantee that one of them will notice the copy. So 0-RTT is only good for what can be repeated, such as a `GET` with no effect.

The browser does not guess that a server speaks HTTP/3. It arrives over TCP, and the response says so: the one from `https://example.com` carries `alt-svc: h3=":443"; ma=86400`, or "for the next 24 hours, try HTTP/3 on UDP port 443". If UDP is blocked, it stays on HTTP/2.

The reason to build this on UDP, instead of changing TCP, is practical. TCP lives in the operating system, and the routers and firewalls along the way know its format and object to changes; all of these take years to update. UDP already gets through them, QUIC is almost entirely encrypted and gives the path nothing to tamper with, and it runs inside the application itself, which can update in weeks.

## What our server does not do

The server in this part is a study version. A real server also:

- keeps the connection open for several requests and decides when to close it, which is the exercise HTTP 7 · Persistent connection;
- reads chunked bodies and answers `100 Continue` to clients that ask for it;
- requires `Host` and rejects `Content-Length` together with `Transfer-Encoding`, which the piece in HTTP 7 also does;
- rejects CR, LF, and NUL in a header value;
- limits the size of the line, the headers, and the body, and the time of each read, against clients that send one byte a minute to hold connections open;
- speaks TLS on port 443, so nobody along the way can read or alter the bytes, which is the next chapter.

Each item is a change to one of the pieces you wrote, and none of them changes the idea: read a stream, find the boundaries, answer in the same format.
