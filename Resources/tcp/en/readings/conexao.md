## Two streams, one connection

A TCP connection is two independent byte streams, one in each direction. ana numbers the bytes it sends to web; web numbers the bytes it sends to ana. Each side picks its own starting point, and the ack one side sends always refers to the other side's sequence numbers.

Every segment carries two halves: the sender's half (my bytes starting at this number) and the receiver's half (from your stream, I have everything up to here and room for this many more bytes). That is why `TCPSender` and `TCPReceiver` are separate pieces, combined by the connection into a single segment.

## The start: SYN

Before sending data, each side tells the other where it starts counting: the **SYN** segment carries the initial sequence number, the **ISN**. SYN occupies one sequence number, 0 in relative terms, even though it carries no data. That way it is acknowledged just like any byte: web's `ack 1` means "I received your 0, expecting 1 next."

Opening takes three messages, and there is a reason for that number. Each side has to know that the other received its ISN. That is two numbers to send and two confirmations to get back; web's confirmation travels with its own SYN, so four become three. This is the **three-way handshake**.

With two messages, web would consider the connection open as soon as it answered. What breaks that is an **old** SYN, from a connection that died long ago, delayed in some corner of the network. web cannot tell that it is old. It would open a connection nobody asked for, with a number ana does not recognize. The third message is where ana says "that number is mine" or, with an RST, "it is not." The resulting rule holds for both sides: nobody treats the connection as open without having seen its own SYN acknowledged.

```figure handshake-segments
Opening and closing the connection, with each side's state. Lose a SYN, or let an old one arrive, and see who notices.
```

The normal case is the Handshake scenario, in relative numbers, counted from each sender's ISN. The handshake is often drawn with a third segment carrying only an ack. Here it piggybacks on data: ana's application wrote all 24 bytes and closed before the handshake finished, so the third segment carries the ack for web's SYN, all 24 bytes, and FIN in one shot.

Losing any of the three gets repaired too. Whoever sent a SYN and saw no ack sends the same SYN again when the timer expires. Because the number is the same, a repeated SYN does not open a second connection. The last case in the figure is the example from RFC 9293, with its numbers.

## Cumulative acks

An ack gives the sequence number of the **first byte still missing**. Everything before it has arrived; nothing is said about what arrived after it. That is why it is called cumulative.

In Handshake, ana's 24 bytes occupy 1 through 24 and FIN occupies 25. Once everything arrives, web replies `ack 26`. ana's final segment, `ack 2`, acknowledges web's SYN (0) and web's FIN (1).

```figure cumulative-ack
Deliver the segments in any order: the ack only moves when the hole at the front is filled, and then it jumps.
```

The piece that assembles the stream this way is the `Reassembler`, and the one that writes the ack is the `TCPReceiver`. Watch the window: it only shrinks with what has entered the stream and has not been read. What is kept out of order already fit inside it.

If an ack is lost, the next one covers everything it covered. The limitation shows up when a middle segment goes missing. In Mid-stream loss, web receives bytes 1 through 1000, misses 1001 through 2000, and receives 2001 through 3000. Both acks it sends say `1001`: the second cannot tell ana that 2001 onward is already buffered. Once the retransmission arrives, the ack jumps straight to `3002`.

## Wire numbers: ISN and 2³² wraparound

In the TCP header, the sequence number is 32 bits wide. It starts at the ISN, adds 1 per byte, and wraps back to 0 after 2³² − 1. Always starting at zero would be risky: a delayed segment from an older connection on the same ports could be accepted by a new one, and an attacker who guesses the expected number could forge segments.

RFC 9293 handles the two dangers with two terms: `ISN = clock + F(both sides' addresses and ports, secret)`. The clock ticks once every 4 microseconds and takes about 4.55 hours to come around, so a new connection's number is already far from what old segments carry. The function F mixes in a key only that machine knows, so a stranger cannot guess the result. A purely random number would solve the second problem without guaranteeing the first.

The pocket network needs every run to be deterministic, so its ISNs are fixed: on the first connection of each scenario, ana starts at 4294966796, bia at 3000000000, and web at 1204555300. ana's ISN sits just 500 below 2³² on purpose, so wraparound happens right away.

In Mid-stream loss, the dropped segment is absolute 1001, which travels on the wire as `seqno 501`. It leaves right after a segment with `seqno 4294966797`, four billion higher.

Inside the stack, working with **absolute** sequence numbers is far cleaner: they start at 0 on SYN and never wrap. `wrap` maps absolute to wire; `unwrap` goes back. Wire `seqno 501` could be absolute 1001, or 1001 plus 2³², or two laps further.

```figure seqno-wrap
The number on the wire is the same on every lap. Drag the checkpoint: `unwrap` picks the closest lap, and the switch happens half a lap away. The ring is not to scale; the line is.
```

The right one is the closest to where the conversation stands, which `unwrap` receives as the checkpoint. There is no doubt because nothing arrives from far away: the window caps the distance at 65,535 bytes here, and at 1 GiB in TCP with window scaling, always less than half a lap (2 GiB).

Network speed plays no part in that. A lap is 4 GiB, which goes by in about 34 s at 1 Gbit/s and in 0.34 s at 100 Gbit/s, and `unwrap` gets both right. The time per lap matters for another problem: a segment delayed by a whole lap would land inside the window again. Real TCP guards against that with a timestamp in every segment, the PAWS mechanism of RFC 7323.

## The end: FIN

**FIN** closes only one direction. When ana sends FIN, it says "I have nothing more to send," while continuing to receive whatever web sends. Like SYN, FIN consumes one sequence number so it can be acknowledged and retransmitted.

The connection ends when both sides have sent FIN and both FINs have been acknowledged. In Handshake, web reads the 24 bytes, sees its inbound stream finished, closes its outbound stream, and sends its own FIN. ana's `ack 2` settles the account.

Each end has to remember where it is in this story, and what it remembers is the connection's **state**. Only three things change it: the program asks for something, a segment arrives, or time passes.

| State | What this end is waiting for | What takes it out |
|---|---|---|
| LISTEN | a SYN from anyone | SYN arrives: sends SYN+ACK |
| SYN_SENT | the ack of its SYN | SYN+ACK arrives: sends an ack |
| SYN_RCVD | the ack of its SYN | the ack arrives |
| ESTABLISHED | data, or the end | the program closes, or FIN arrives |
| FIN_WAIT_1 | the ack of its FIN | the ack arrives, or the other side's FIN |
| FIN_WAIT_2 | the other side's FIN | FIN arrives: sends an ack |
| CLOSING | the ack of its FIN, having received the other's | the ack arrives |
| CLOSE_WAIT | its own program to close | the program closes: sends FIN |
| LAST_ACK | the ack of its FIN | the ack arrives |
| TIME_WAIT | everything still on the way to die out | a fixed time passes |
| CLOSED | nothing | the program connects or listens |

```figure tcp-state-machine
Each end's states. Close from one side, from both at once, or abort, and follow the two tokens; the dashed ones exist in real TCP and not in the pocket network.
```

Only the end that sends the first FIN goes through TIME_WAIT, or both if they close together; the chapter "What a real TCP adds" explains what it is for. CLOSE_WAIT is the opposite: no segment is missing there, only the program's call to `close`. A server with thousands of connections stuck in CLOSE_WAIT almost always has a code path that forgot to close.

The pocket network simplifies teardown. It has no TIME_WAIT, it calls both FIN_WAIT_1 and FIN_WAIT_2 FIN_WAIT, and it calls LAST_ACK what the RFC calls CLOSING. You barely see ESTABLISHED in Handshake, because ana sends FIN along with the data; in Full window it stays there from 84 to 2,336 ms.

## Half closed, aborted, and flooded

Because each FIN closes only one direction, a connection can stay **half closed** for as long as it likes. That is useful: ana says "my request is complete" and keeps reading the response. In an operating system this is `shutdown(SHUT_WR)`, which sends FIN without closing the reading side.

There is also the abrupt exit, **RST**. Whoever receives it marks an error on both streams and forgets the connection, without waiting. It goes out when a SYN arrives at a port nobody listens on, when a segment arrives for a connection the machine does not know, or when a program closes with data it never read.

State has a cost too. In SYN_RCVD, web is already holding the connection before it knows whether ana exists. An attacker sends SYNs with fake addresses, never answers, and the queue of half-open connections fills up until web turns away real clients: a **SYN flood**. The defense, the **SYN cookie**, reuses the ISN idea. web computes its number with a secret function of the addresses and stores nothing. If the ack comes back with that number plus one, it can only have come from whoever received the reply, and the connection is created then.

## Try it

Open the Pocket Network on Handshake and step through the six segments of the normal case. Then switch to Mid-stream loss and look for `seqno 501`, and in Full window see how long ana stays in ESTABLISHED.
