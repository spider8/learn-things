## What was left out

The stack you build delivers bytes intact and in order, which is the core of TCP. The TCP running on your computer does quite a bit more, mostly to avoid overwhelming the network or wasting time. This chapter compares each missing piece with what the pocket network does. The next one leaves the stack and looks at the path between the two ends.

## Congestion control

The receiver's window protects the receiver, but the network in between fills up too. The previous chapter showed the missing piece: `cwnd`, a second window that the sender works out on its own and cuts at the first sign of loss. Your `TCPSender` obeys only `rwnd`. If everyone did the same, routers would live with full queues, like the internet of 1986.

## Checksum

A bit can flip on the cable, in a router's memory, or because of a faulty driver, and a `500` arrives as `508` with nothing looking wrong. Against that, TCP carries a **checksum**, a 16-bit number computed from the header, the data, and a pseudo-header with the source and destination IP addresses. The receiver redoes the sum and drops the segment if it does not match. To the sender it looks like a loss, and retransmission takes care of the rest.

The computation is a sum. The sender leaves zero in the checksum field, cuts everything into 16-bit words, and adds them; whatever goes past 16 bits, the carry, is added back at the bottom. Then it flips every bit of the result. In the IP header of ana's SYN, the sum is `196E2`, it becomes `96E3` once the carry is added back, and the checksum is `691C`. The receiver adds the same words with the checksum included, and there is only one right answer: `FFFF`, because a number plus its inverse has every bit set to 1.

```figure internet-checksum
The 16-bit sum over the SYN's IP header. Flip a bit and it notices; swap two words and it does not.
```

The sum is cheap and weak. It cannot see the order of the words, or two errors that cancel out, and random damage gets through once in 65,536. So it does not work alone: Ethernet has a much stronger CRC over the whole frame, and TLS checks every piece with a key only the two ends have. The CRC, though, is redone on every link, and it misses the bit that flipped inside the router, between one link and the next. TCP's checksum is the one that holds end to end.

IPv4 has its own, covering only its own header, and every router has to redo it because it took 1 off the TTL. IPv6 gave it up. In the pocket network headers are objects and wires never flip bits: they only drop whole frames.

## MSS and Nagle

The **MSS** is the largest chunk of data allowed in a single segment. Each endpoint announces its own in SYN; over Ethernet it is typically 1,460 bytes. Here it is fixed at `MAX_PAYLOAD_SIZE`, 1,000 bytes.

**Nagle's algorithm** handles the opposite case: an application writing tiny drips, one byte per keystroke. Sending a segment per byte would spend 40 bytes of header for 1 byte of data. While unacknowledged data is already in flight, the sender holds small writes and coalesces them into a single segment sent once the ack arrives or a full MSS accumulates. Our sender emits whatever is ready on every `push`: in the test "SYN ack opens the window", `world` leaves immediately while `hello` is still in flight.

The other end has a similar way to save, the **delayed ack**. An ack on its own also costs 40 bytes, and an application that just received a request should answer soon. So the receiver waits a little, to let the ack ride along with the response. RFC 9293 requires the wait to stay under 500 ms; on Linux it starts at 40.

Each one is good alone, and the two together get stuck. Say the program on ana writes a request in two pieces, 1 ms apart, and only then waits for the response. Nagle holds the second piece until the first one's ack comes back. web holds that ack until it has something to say, and it has nothing, because the second piece is missing. Nothing moves until the ack timer runs out.

```figure nagle-delayed-ack
Small pieces written back to back. Turn on Nagle and delayed acks: alone they save packets, together they wait for each other.
```

Without Nagle, web has the request at 22 ms; with both, at 103, almost five times as long, and nothing was lost. The right fix is not to write in pieces: build the whole request and call `write` once. The other is to turn Nagle off with `TCP_NODELAY`, as games do. In Go, every TCP connection starts out that way.

## Measuring round-trip time

No fixed RTO fits every path. One second is an eternity between ana and web, 42 ms apart; 10 ms would make ana retransmit everything for nothing, since no ack comes back that soon. Real TCP times how long each segment takes until its ack returns, a sample *R*, and RFC 6298 says how to turn those samples into an RTO. It keeps two averages: **SRTT**, the smoothed round trip, and **RTTVAR**, how much it tends to vary.

```ts
// first sample R
SRTT = R;
RTTVAR = R / 2;

// each new sample R
RTTVAR = 3/4 * RTTVAR + 1/4 * Math.abs(SRTT - R);
SRTT = 7/8 * SRTT + 1/8 * R;

// after each update
RTO = SRTT + 4 * RTTVAR;
```

With the 42 ms round trip between ana and web, the first sample yields an RTO of 126 ms. If the next ones are the same, the variation shrinks and the RTO comes down toward 42. The slack between the two is the variation's share, and it weighs four times as much: on a steady path the wait can be short, and on a path that swings it has to cover the swing.

```figure rto-estimator
Drag the samples: the RTO follows the average plus four times the variation. A sample above the curve is a needless retransmission.
```

In the figure, a router's queue fills and the round trip jumps from 42 to 120 ms. The RTO had come down to 77, and the segment is resent without having been lost. That kind of scare is why there is a floor. The RFC recommends rounding anything below 1 s up to 1 s. Linux uses 200 ms, and in a different way: the floor applies to the variation term, not to the total. Its RTO is `SRTT + max(200 ms, 4 × RTTVAR)`, about 242 ms between ana and web.

A retransmitted segment's sample stays out of the math, because there is no telling whether the ack answered the first copy or the second. That is **Karn's** algorithm, and it brings a problem of its own: with no samples, the RTO would never learn that the path got slower. The doubling from the chapter on loss solves it. The doubled RTO stays in effect until a segment gets through on the first try and yields a clean sample.

The same RFC restarts the timer on every ack acknowledging new data, even partway through a segment; our stack, like CS 144, restarts it only when an ack covers an entire segment.

## TIME_WAIT

The last ack of a connection has no ack of its own. Whoever sends it never learns whether it arrived, so the side that closes first does not forget the connection: it stays in **TIME_WAIT** for twice the maximum time a segment can live in the network. On Linux that is 60 s in all.

There are two reasons. If the last ack is lost, the other side retransmits its FIN, and someone must be there to answer again. And delayed segments from this connection must die out before a new connection with the same addresses and ports mistakes them for its own.

```figure time-wait
The last ack has no ack of its own. Lose it and see what TIME_WAIT saves.
```

The wait has a price for programs that open and close many short connections. Each one ties up an outgoing port for a minute, and Linux has 28,232 of them by default, from 32768 to 60999. Toward a single server, that allows at most 470 new connections per second; the next one finds no free port. It is one more reason to use the same connection for several requests, as HTTP/1.1 does.

In Handshake, ana closes first: after `ack 2`, it would spend a minute in TIME_WAIT. The pocket network skips that step.

## Header options

The TCP header has room for up to 40 bytes of options, mostly negotiated in SYN. MSS is one; three others matter.

- **Window scaling**: the 16-bit window field caps out at 65,535 bytes. On a fast, long path that is tiny: 1 Gbit/s across a 100 ms round trip holds 12.5 MB in flight. Scaling shifts the window by a power of 2, up to 2¹⁴, raising the ceiling to roughly 1 GiB.
- **Timestamps**: each segment stamps when it was sent, and the ack echoes it back. That lets TCP measure RTT on every ack, even retransmissions, and helps reject stale segments after sequence wraparound, which at 10 Gbit/s takes under 4 seconds.
- **SACK**: a cumulative ack only marks the start of the first hole. With selective acknowledgments, the receiver also lists contiguous blocks received beyond it. In Mid-stream loss, web would say "missing 1001, already have 2001 to 3000," and ana would know to retransmit only the one missing segment.

## Try it

Open the Pocket Network on Mid-stream loss and spot where real TCP would behave differently: the full second of waiting, which a measured RTO would cut to about 242 ms on Linux, and the duplicate ack, which with SACK would already report that 2001 arrived.

Two calculations from this chapter are pieces for you to write: `internetChecksum` opens Protocols in Bytes, and `RTTEstimator` is optional, at the bottom of the sidebar.
