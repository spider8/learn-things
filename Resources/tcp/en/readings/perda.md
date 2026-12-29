## Two questions

A TCP sender constantly answers two questions. How much can I send without hearing back? And how long should I wait before assuming something was lost? The first answer is the **window**; the second is the **RTO**, the retransmission timeout. Both values evolve during a connection, and the Mid-stream loss and Full window scenarios show each one in action.

## The receiver's window

Without a window, the safe approach would be to send one segment, wait for its ack, and only then send the next. With 1,000 bytes per segment and a 42 ms round trip, that is 1,000 bytes every 42 ms: 23.8 kB/s. A wire a thousand times faster barely helps, because nearly all of that time is waiting.

The way out is to have several segments on the path at once. Everything sent and not yet acknowledged is **in flight**, and the most that may be in flight is the window. At most one window leaves per round trip, which gives the bound on every connection: **throughput ≤ window ÷ RTT**, where RTT is the round-trip time. At the same 42 ms, a 2,000-byte window gives 47.6 kB/s; the pocket network's 32,000 give 762 kB/s, about 6.1 Mbit/s; and 65,535 give 1.56 MB/s, about 12.5 Mbit/s.

Turned around, the same formula says how much must be in flight to fill a link. For 1 Gbit/s, which is 125 MB/s, at 42 ms, it takes 5.25 MB. That number is the **bandwidth-delay product**. The window field has 16 bits and stops at 65,535; the chapter "What a real TCP adds" shows the option that multiplies it.

The receiver picks the size. Every returning segment carries, alongside its ack, how many more bytes fit on the far side: the free space in its inbound `ByteStream`, capped at 65,535. The sender keeps two numbers. UNA is the first byte not yet acknowledged, and NXT is the next one to leave. The rule is `UNA ≤ NXT ≤ UNA + window`, always. When an ack covers the front, UNA moves forward and the limit moves with it: this is the **sliding window**.

```figure sliding-window
The window over the stream. Change its size, play it, and lose a block: the frame only moves when its front is acknowledged.
```

With the window at 1,000, the sender is back to stop-and-wait. Doubling the window doubles the throughput, until it fills the link; past that point, more window does not help. And one block lost at the front stops everything. The ones behind it arrive, but their acks repeat the number of the hole, UNA does not move, the window fills up, and ana goes quiet with three blocks already sitting on the other side.

## In flight and the timer

Every sent segment stays in a list until an ack covers it completely. There is a single timer, not one per segment. It starts when a segment goes out while the timer was stopped. If elapsed time reaches RTO, the sender retransmits **only the oldest segment in the list**, doubles RTO, and restarts the clock. When an ack arrives covering an entire segment, that segment leaves the list, RTO resets to initial, consecutive retransmissions reset to zero, and the timer restarts, or stops if the list is now empty. An ack covering only part of a segment removes nothing and leaves the timer untouched.

Those rules are CS 144's, and RFC 6298 is more careful in two places. There, any ack that acknowledges new data restarts the timer, even if it covers only part of a segment. And a doubled RTO does not go back to its initial value with just any ack: it stays doubled until there is a fresh round-trip measurement, and the ack of a retransmitted segment does not count as one. If it was the SYN that had to be repeated, data starts out with an RTO of 3 s.

In Mid-stream loss, ana sends three 1,000-byte segments and the middle one is dropped on the wan. Ack 1001 arrives twice, and the retransmission only leaves at 1,126 ms, 1,000 ms after the new ack. The duplicate ack acknowledges nothing new and leaves the timer alone.

It still carries news: something arrived after the hole. Real TCP uses that hint. On the third duplicate ack it retransmits right away, without waiting for RTO; this is **fast retransmit**. It takes three rather than one because segments that merely swapped places along the way also produce a duplicate or two. With the **SACK** option, each ack also lists the blocks that arrived past the hole, and the sender learns about several holes at once. None of this would help in Mid-stream loss: only one segment follows the lost one, so only one duplicate arrives. The figure sends seven, so the difference shows.

```figure loss-recovery
Choose what is lost and how the sender finds out. The bars are to scale: waiting for the RTO costs a second; three duplicate acks, less than one round trip.
```

Losing segment 1001 takes 1,084 ms with the timer and 92 ms with duplicate acks, against 54 ms with no loss. With two holes, fast retransmit repairs one per round trip and finishes at 136 ms; SACK repairs both together and finishes at 96. Losing the **last** segment costs an RTO either way, because nothing arrives after it to produce duplicates. Linux then sends a probe after two silent round trips (RFC 8985), precisely to provoke an ack. And losing just an ack costs nothing: the next one covers the same bytes.

Waiting a full second seems long for a 42 ms round trip, and it is. The pocket network fixes initial RTO at 1,000 ms. Real TCP measures round-trip time throughout the connection and derives RTO from those samples; the chapter "What a real TCP adds" works through the formula.

## Exponential backoff

When a segment goes unanswered, it might be bad luck or it might be a congested network. In the second case, retrying at the same pace only deepens the queue. That is why every consecutive retransmission doubles RTO.

In the Routing scenario, ana tries to connect to 8.8.8.8 and nobody answers:

```figure rto-backoff
ana sends the SYN at 50 ms and repeats it at 1,050 and 3,050 ms, because RTO doubles from 1 s to 2 s and 4 s. The scenario ends before the next one; with no answer, the connection would give up 511 s after the first.
```

If consecutive retransmissions exceed 8, the connection gives up. Adding the waits of 1, 2, 4, and so on up to 256 s gives 511 s, more than eight minutes. The pocket network never gets that far, because the scenario ends first. A single ack covering an entire segment resets the count to zero.

## Zero window and probing

The window can also close completely. In the Full window scenario, web's inbound queue holds at most 2,000 bytes, and its application reads 500 every 250 ms. ana wants to send 6,000. Two segments fill the window, and the acks come back with window 1,000 and then 0. ana has no idea whether web will read soon or never.

Our stack's receiver does not speak up when the application reads; it only talks when a segment arrives. If ana sat waiting for an update, both sides would stay stuck forever, each waiting on the other.

The way out is **probing**. To the sender, a zero window counts as 1: ana sends a single byte. If it fits, it enters the stream and the ack brings back the new window. If it does not fit, web drops the byte and replies with window 0 again. That byte sits in the list like any other segment and repeats every RTO, without doubling RTO and without counting as a retransmission: a closed window is not network congestion, just a busy receiver. That rule comes from CS 144. RFC 9293 recommends waiting one RTO before the first probe and increasing the interval between later ones exponentially.

```figure window-fills
web's queue fills, the window closes, and ana probes. Turn on window updates and compare the silence; then turn both off.
```

web read 500 bytes at 355 ms and already had space, yet the next probe did not leave until 1,210 ms. That is 958 ms with nothing on the wire, the price of a receiver that says nothing. A real TCP sends a **window update** when a read frees up space, and the probe is only there in case the update is lost.

Turn the update on in the figure and the longest silence barely changes: 834 ms. The probe is to blame. web threw away byte 2,501 because the window was zero, yet ana counts it as sent. The update arrives at 376 ms, ana sends 499 bytes starting at 2,502, and they sit in the `Reassembler` behind a one-byte hole. Only the RTO, at 1,168 ms, sends 2,501 again. Linux avoids the hole with an empty probe that carries the number of a byte already acknowledged: web answers with its window, and no new byte gets lost.

## Speaking up too often costs too

The first probe in Full window opened a window of 499 bytes, and ana used it immediately, with a 499-byte segment. Picture web's application reading 10 bytes at a time, with an update after every read. ana would send 10-byte segments, each carrying 40 bytes of IP and TCP headers. This state has a name, **silly window syndrome**, and it does not clear up by itself: every small segment opens another small space.

RFC 9293 requires both sides to avoid it. The receiver only advances the announced window once it has grown by at least one full segment or half the buffer, whichever is smaller. The sender waits until it has a full segment to send. The pocket network does neither, which is why the 499-byte window shows up.

Acks have a cost too. Here every segment gets its own. A real receiver holds back: it acknowledges every second full-sized segment, or within 500 ms if the second one does not come, so half of the acks never exist. The exception is anything that arrives out of order, which it acknowledges at once, because those duplicate acks are what reports the loss.

## Try it

Open the Pocket Network on Mid-stream loss and watch the full second of silence between the duplicate ack and the retransmission. Then switch to Full window and follow the 1-byte probes and zero-window acks.
