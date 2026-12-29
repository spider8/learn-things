## Bytes without edges

When ana writes a 72-byte request, web does not receive "a request". It receives bytes, in the right order, in however many pieces the network likes. It may be a single piece; it may be two, cut in the middle of `Host`; it may be one piece with the end of this request and the start of the next. The `send` on one side and the `recv` on the other have no relationship in size at all.

That is what it means for TCP to be a **byte stream**. It guarantees that all the bytes arrive, once each, in order; it guarantees nothing about how they are grouped. Whoever needs messages has to mark where they end, and HTTP marks them with the CRLF at the end of each line, the empty line at the end of the headers, and `Content-Length` at the end of the body.

The mistake is easy to make because, on your own machine, with small messages, each `recv` usually returns one whole `send`. That is a coincidence of timing, not a guarantee. Code that counts on it passes every local test and breaks on the first network with a delay.

## UDP is the opposite

Comparing TCP with UDP, the other transport, helps show what TCP does. UDP sends **datagrams**: each `send` becomes one packet, and on the other side each `recv` returns one whole packet, with the same boundary. But a datagram can be lost, arrive twice, or overtake the one before it, and nobody tells you. And if `recv` asks for fewer bytes than the datagram has, the rest is thrown away: a `recv(4)` on a 6-byte datagram returns 4, and the next call already brings another datagram.

```figure tcp-udp-boundaries
The same three sends. Change the `recv` size and lose a packet: TCP loses the edges, UDP loses messages.
```

Side by side:

| | TCP | UDP |
|---|---|---|
| **Unit** | byte stream | datagram |
| **Message boundaries** | not preserved | preserved |
| **Loss** | retransmits | goes unnoticed |
| **Order** | guaranteed | not guaranteed |
| **Connection** | handshake first, FIN at end | none |

HTTP up to version 2 uses TCP because it needs everything to arrive; it draws the boundaries itself. HTTP/3 replaced TCP with QUIC, which runs on top of UDP and rebuilds reliability on its own, for reasons covered in the chapter *Bytes, HTTP/2, and HTTP/3*.

## Reading in pieces

One way to feel this is to read a text file a few bytes at a time and assemble the lines: keep what came in, look for a `\n`, hand over the line when you find one, and continue with the leftovers. Swap the file for a TCP connection and the code does not change: it is the same problem.

Every piece in this part follows that pattern. The caller collects what has arrived in a **buffer** and hands it to the piece; the piece answers how many bytes it could use. It used 16? They leave the buffer, and what is left is the start of the next line. It used 0? That is not an error: bytes are missing, and the thing to do is wait and call again with more.

```figure request-line-bytes
Cut the 72 bytes wherever you like and play: the piece only consumes once a line is complete, and the parsed request is always the same.
```

No piece blocks waiting for the rest, and none throws away what it does not understand yet. It is the idea of the `Reassembler` one floor up: there the wait was for a hole in the middle to fill; here it is for a CRLF at the end.

## What waiting costs

The pattern has two prices. The first is searching again. Each call scans the buffer from the start looking for the CRLF, and at one byte at a time the 72 bytes of the request are looked at 671 times: 1 + 2 + … + 16 on the first line, and the same on the others. Here it makes no difference. On an 8 KB line delivered that way it would be 33 million, which is why a production parser remembers how far it has already searched.

The second is memory. A client that never sends the CRLF makes the buffer grow without end, and a thousand such clients take the server down. Every real server sets a limit: Node refuses headers above 16 KB, and nginx refuses lines above 8 KB. Ours sets none, and that alone is reason enough to keep it off the internet.

## Try it

Open the Pocket Network on the **GET /book with loss** scenario. The response is about 6,000 bytes and leaves web in seven segments; the third is lost on the link and only arrives after the retransmission. ana's parser sees none of this: it receives bytes in order, in pieces that have nothing to do with HTTP's lines.

With `nc` you can see the same thing on your own machine. In one terminal, `nc -l 8080` listens and prints whatever arrives; in another, `curl http://localhost:8080/` sends a request. `nc` shows the raw request, with an empty line at the end, and `curl` sits waiting for a response nobody is going to send.
