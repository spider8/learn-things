## Bytes without edges

When ana writes a 72-byte request, web does not receive "a request". It receives bytes, in the right order, in however many pieces the network likes. It may be a single piece; it may be two, cut in the middle of `Host`; it may be one piece with the end of this request and the start of the next. The `send` on one side and the `recv` on the other have no relationship in size at all.

That is what it means for TCP to be a **byte stream**. It guarantees that all the bytes arrive, once each, in order; it guarantees nothing about how they are grouped. Whoever needs messages has to mark where they end, and HTTP marks them with the CRLF at the end of each line, the empty line at the end of the headers, and `Content-Length` at the end of the body.

## UDP is the opposite

The course compares TCP with UDP, and the comparison helps show what TCP does. UDP sends **datagrams**: each `send` becomes one packet, and on the other side each `recv` returns one whole packet, with the same boundary. But a datagram can be lost, arrive twice, or overtake the one before it, and nobody tells you.

```
                       TCP                          UDP
unit                   byte stream                  datagram
message boundaries     not preserved                preserved
loss                   retransmits                  goes unnoticed
order                  guaranteed                   not guaranteed
connection             handshake first, FIN at end  none
```

HTTP up to version 2 uses TCP because it needs everything to arrive; it draws the boundaries itself. HTTP/3 replaced TCP with QUIC, which runs on top of UDP and rebuilds reliability on its own, for reasons covered in the last chapter.

## Reading in pieces

The course's first exercise reads a text file 8 bytes at a time and assembles the lines: it keeps what came in, looks for a `\n`, hands over the line when it finds one, and continues with the leftovers. Then it swaps the file for a TCP connection, and the code does not change. It is the same problem.

Every piece in this part follows that pattern. Each one receives what has arrived so far and answers how much it could use:

```
parseRequestLine("GET / HT")             → nothing yet, 0 bytes used
parseRequestLine("GET / HTTP/1.1\r\nHo") → GET / 1.1, 16 bytes used
```

The caller keeps the bytes that were not used and tries again when more arrive. No piece blocks waiting for the rest, and none throws away what it does not understand yet. It is the idea of the `Reassembler` one floor up: there the wait was for a hole in the middle to fill; here it is for a CRLF at the end.

## Try it

Open the Pocket Network on the **GET /book with loss** scenario. The response is about 6,000 bytes and leaves web in seven segments; the third is lost on the link and only arrives after the retransmission. ana's parser sees none of this: it receives bytes in order, in pieces that have nothing to do with HTTP's lines.

With `nc` you can see the same thing on your own machine. In one terminal, `nc -l 42069` listens and prints whatever arrives; in another, `curl http://localhost:42069/` sends a request. `nc` shows the raw request, with an empty line at the end, and `curl` sits waiting for a response nobody is going to send.
