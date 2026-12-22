## Bytes without edges

When ana writes a 72-byte request, web does not receive "a request". It receives bytes, in the right order, in however many pieces the network likes. It may be a single piece; it may be two, cut in the middle of `Host`; it may be one piece with the end of this request and the start of the next. The `send` on one side and the `recv` on the other have no relationship in size at all.

That is what it means for TCP to be a **byte stream**. It guarantees that all the bytes arrive, once each, in order; it guarantees nothing about how they are grouped. Whoever needs messages has to mark where they end, and HTTP marks them with the CRLF at the end of each line, the empty line at the end of the headers, and `Content-Length` at the end of the body.

## UDP is the opposite

Comparing TCP with UDP, the other transport, helps show what TCP does. UDP sends **datagrams**: each `send` becomes one packet, and on the other side each `recv` returns one whole packet, with the same boundary. But a datagram can be lost, arrive twice, or overtake the one before it, and nobody tells you.

```figure tcp-udp-boundaries
The same three sends over TCP and over UDP: one keeps every byte and loses the edges, the other keeps the edges and may lose or reorder whole datagrams.
```

Side by side:

| | TCP | UDP |
|---|---|---|
| **Unit** | byte stream | datagram |
| **Message boundaries** | not preserved | preserved |
| **Loss** | retransmits | goes unnoticed |
| **Order** | guaranteed | not guaranteed |
| **Connection** | handshake first, FIN at end | none |

HTTP up to version 2 uses TCP because it needs everything to arrive; it draws the boundaries itself. HTTP/3 replaced TCP with QUIC, which runs on top of UDP and rebuilds reliability on its own, for reasons covered in the last chapter.

## Reading in pieces

One way to feel this is to read a text file a few bytes at a time and assemble the lines: keep what came in, look for a `\n`, hand over the line when you find one, and continue with the leftovers. Swap the file for a TCP connection and the code does not change: it is the same problem.

Every piece in this part follows that pattern. Each one receives what has arrived so far and answers how much it could use:

```figure request-line-bytes
`parseRequestLine` called with `GET / HT` returns nothing and uses 0 bytes; with `GET / HTTP/1.1\r\nHo` it returns the line, uses 16 bytes, and leaves `Ho`.
```

The caller keeps the bytes that were not used and tries again when more arrive. No piece blocks waiting for the rest, and none throws away what it does not understand yet. It is the idea of the `Reassembler` one floor up: there the wait was for a hole in the middle to fill; here it is for a CRLF at the end.

## Try it

Open the Pocket Network on the **GET /book with loss** scenario. The response is about 6,000 bytes and leaves web in seven segments; the third is lost on the link and only arrives after the retransmission. ana's parser sees none of this: it receives bytes in order, in pieces that have nothing to do with HTTP's lines.

With `nc` you can see the same thing on your own machine. In one terminal, `nc -l 8080` listens and prints whatever arrives; in another, `curl http://localhost:8080/` sends a request. `nc` shows the raw request, with an empty line at the end, and `curl` sits waiting for a response nobody is going to send.
