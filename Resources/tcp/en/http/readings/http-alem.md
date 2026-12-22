## Characters are not bytes

Throughout this course, one character of a string counts as one byte. For the TCP stack that is enough; for HTTP, which carries text in any language, the difference matters. `Content-Length` counts **bytes**, and the UTF-8 encoding uses one to four bytes per character:

```figure utf8-bytes
`a` takes 1 byte in UTF-8, `ñ` takes 2, `€` takes 3, and `🙂` takes 4: four characters, ten bytes.
```

web's `GET /` page is plain ASCII in English, but its Portuguese version has accents. Either way, the server encodes the text to UTF-8 before measuring it, and only then writes `Content-Length`. For text with accents, measuring before encoding would give a number smaller than the bytes on the wire, and the client would cut off the end of the page. The `charset=utf-8` in `Content-Type` tells the client how to decode the bytes back into text.

## Binary files

To HTTP, a PNG is the same as a page: bytes with a `Content-Type` and a length. The body can hold any byte value, including zero, and any number of CRLFs, because nobody looks for lines inside it. That is why the body is measured, not delimited.

The signature at the start of every PNG shows what used to happen when something treated binary data as text:

```figure png-signature
The eight bytes that open every PNG, and how they arrive after each conversion: the byte that changed gives the damage away.
```

The `89` detects a channel that cleared the eighth bit. The CR LF detects a line-ending conversion from Windows to Unix, and the lone LF detects the conversion in the other direction. The `1A`, Ctrl-Z, made the command line of old PCs stop right there when it displayed the file. A file that went through one of those conversions arrives with a broken signature and is rejected at once. In the **GET /globe.png** scenario, the 150 bytes of an image cross the pocket network, and the HTTP Client screen draws the image that arrived.

A video goes out the same way, with the same code. The size changes; the idea does not.

## HTTP/2: the same meaning in frames

HTTP/2 (RFC 9113) does not touch methods, codes, or fields, only the format on the wire. The message becomes binary **frames** with a length and a type: a `HEADERS` frame with the fields, `DATA` frames with the body. Each frame carries a **stream** number, and several requests and responses interleave on the same TCP connection. A slow response no longer holds up the others.

Headers are compressed with HPACK, which keeps a table of the fields already sent: a `User-Agent` repeated on every request becomes a one-byte index. In practice, browsers only use HTTP/2 over TLS, so it almost always shows up encrypted.

One kind of blocking remained: TCP's own. If a segment is lost, the `Reassembler` holds back everything that came after it until the retransmission arrives, including frames from other streams that had nothing to do with the loss.

## HTTP/3: replacing TCP

HTTP/3 (RFC 9114) runs over **QUIC** (RFC 9000), which runs over UDP. QUIC rebuilds what TCP did: sequence numbers, acks, retransmission, congestion control. But each stream has its own order, and a loss delays only the streams that had data in that packet. TLS 1.3 encryption is built into the protocol itself, and a connection to a server visited before can carry data in its very first packet.

The reason to build this on UDP, instead of changing TCP, is practical. TCP lives in the operating system, and the routers and firewalls along the way know its format and object to changes; all of these take years to update. UDP already gets through them, QUIC is almost entirely encrypted and gives the path nothing to tamper with, and it runs inside the application itself, which can update in weeks.

## What our server does not do

The server in this part is a study version. A real server also:

- keeps the connection open for several requests, and decides when to close it;
- reads chunked bodies and answers `100 Continue` to clients that ask for it;
- requires `Host` and rejects `Content-Length` together with `Transfer-Encoding`;
- limits the size of the line, the headers, and the body, and the time of each read, against clients that send one byte a minute to hold connections open;
- speaks TLS on port 443, so nobody along the way can read or alter the bytes.

Each item is a change to one of the pieces you wrote, and none of them changes the idea: read a stream, find the boundaries, answer in the same format.
