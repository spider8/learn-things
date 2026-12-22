## Two questions

A TCP sender constantly answers two questions. How much can I send without hearing back? And how long should I wait before assuming something was lost? The first answer is the **window**; the second is the **RTO**, the retransmission timeout. Both values evolve during a connection, and the Mid-stream loss and Full window scenarios show each one in action.

## The receiver's window

Every returning segment carries, alongside its ack, how many more bytes fit on the receiving side. That number is the free capacity of the receiver's inbound `ByteStream`, capped at 65,535 because the header field is 16 bits wide. The sender may have as many sequence numbers in flight as the window says, counting from the latest ack, and not one more. With each ack that limit moves forward too: this is the **sliding window**. Everything sent and not yet acknowledged is **in flight**.

In the Full window scenario, web's inbound queue holds at most 2,000 bytes, and its application reads 500 every 250 ms. ana wants to send 6,000.

```figure window-fills
Each row shows when the message leaves. web announces window 2000, ana sends bytes 1 to 2000, and the acks return with window 1000 and then 0; the other 4,000 bytes wait.
```

In two segments, ana filled the entire window and stopped. It has no idea whether web will read soon or never; it only knows it cannot send more than web said fits.

## In flight and the timer

Every sent segment stays in a queue until an ack covers it completely. There is a single timer, not one per segment. It starts when a segment goes out while the timer was stopped. If elapsed time reaches RTO, the sender retransmits **only the oldest segment in the queue**, doubles RTO, and restarts the clock. When an ack arrives covering an entire segment, that segment leaves the queue, RTO resets to initial, consecutive retransmissions reset to zero, and the timer restarts, or stops if the queue is now empty. An ack covering only part of a segment removes nothing and leaves the timer untouched. (RFC 6298 restarts the timer on any ack acknowledging new data, even mid-segment; this course follows CS 144.)

In Mid-stream loss, ana sends three 1,000-byte segments and the middle one is dropped on the wan.

```figure loss-recovery
Each row shows when ana sends or receives. Segment 1001 is lost, ack 1001 arrives twice, and the retransmission only leaves at 1,126 ms, 1,000 ms after the new ack.
```

The duplicate ack acknowledges nothing new and leaves the timer alone. Real TCP treats duplicate acks as a hint of loss and retransmits after the third one without waiting for RTO. Our stack's sender does not do that, and here only one duplicate arrives anyway, so fast retransmit would not trigger either.

Waiting a full second seems long for a 42 ms round trip, and it is. The pocket network fixes initial RTO at 1,000 ms. Real TCP measures round-trip time throughout the connection and derives RTO from those samples; the next chapter shows the formula.

## Exponential backoff

When a segment goes unanswered, it might be bad luck or it might be a congested network. In the second case, retrying at the same pace only deepens the queue. That is why every consecutive retransmission doubles RTO.

In the Routing scenario, ana tries to connect to 8.8.8.8 and nobody answers:

```figure rto-backoff
ana sends the SYN at 50 ms and repeats it at 1,050 and 3,050 ms, because RTO doubles from 1 s to 2 s and 4 s. The next one would be at 7,050 ms, after the scenario ends.
```

If consecutive retransmissions exceed 8, the connection gives up. A single ack covering an entire segment resets that count to zero.

## Zero window and probing

Back to Full window: ana received window 0. Our stack's receiver does not send unsolicited updates when the application reads; it only speaks when a segment arrives. If ana sat waiting for an update, both sides would deadlock forever, each waiting on the other.

The escape hatch is **probing**. To the sender, a zero window counts as 1: ana sends a single byte. If it fits, it enters the stream and the ack brings back the new window. If it does not fit, web drops the byte and replies with window 0 again. That byte sits in the queue like any other segment and repeats every RTO, without doubling RTO and without counting as a retransmission: a closed window is not network congestion, just a busy receiver. That rule comes from CS 144. RFC 9293 recommends waiting one RTO before the first probe and increasing the interval between later ones exponentially.

```figure window-probe
Each row shows when the message leaves or the application reads. The probe with byte 2001 fits and opens a window of 499; the one with byte 2501 does not fit at 210 ms, repeats at 1,210 ms, and returns with window 1999.
```

web read 500 bytes at 355 ms and already had space, yet the next probe did not leave until 1,210 ms. That nearly full second of silence is the cost of a receiver that sends no window updates. A real TCP announces it when the application frees up space, and the probe is only there in case that update is lost.

## Try it

Open the Pocket Network on Mid-stream loss and watch the full second of silence between the duplicate ack and the retransmission. Then switch to Full window and follow the 1-byte probes and zero-window acks.
