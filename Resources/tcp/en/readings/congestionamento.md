## The network has a queue too

In October 1986, the link between a laboratory in Berkeley and the university next door, less than 400 meters away, dropped from 32 thousand bits per second to 40. No wire had been cut. Senders saw their acks take too long, concluded the segments were lost, and sent another copy into a network that was already full. The episode opens Van Jacobson's 1988 paper, and the fix he proposed is the subject of this chapter.

A router receives over fast links and often has to deliver over a slower one. Whatever arrives before it can leave waits in a **queue**, and the queue has a size: once it fills up, the router drops. The slowest link on the path is the **bottleneck**, and it decides how much the connection can carry.

The figure shows a path that holds 20 segments per round trip, with a queue of 10 at its entrance. Half of the slots are data on the way out and half are acks on the way back, because a segment counts as in flight until its ack arrives.

```figure bottleneck-queue
Beyond what fits in the path, throughput stops rising and the queue grows.
```

Up to 20 segments, sending more delivers more. From 21 to 30, the link still delivers 20 per round trip, and the rest just wait: with 30 in flight, a round trip takes 1.5 times what it takes on the empty path. From 31 on, segments are dropped. Delay grows **before** there is any loss, and a sender that only notices loss finds out late.

In the pocket network, links almost always do nothing but delay, and any number of frames fits in them at once. The exception is the Bottleneck scenario, where the wan takes one frame every 4 ms and r1 holds up to 10 waiting. ana sends the receiver's whole window at once, 32 segments, and 21 are discarded. `TCPSender` repairs one hole per RTO, and 40,000 bytes that would occupy the wire for 160 ms take 22 seconds.

## Two windows

The window you already know belongs to the receiver, `rwnd`. It is written in every ack and protects the receiving queue. Nobody writes down how much fits in the network in between, because nobody knows: it depends on the path and on who else is using it.

So the sender keeps a second window of its own, the **congestion window**, or `cwnd`. It never appears on the wire. It is a guess about how much the network can take, corrected all the time by what happens to the segments. What is in flight never exceeds the smaller of the two: `min(cwnd, rwnd)`.

The pace comes from the acks themselves. With the window full, a segment can leave only when an ack frees up space, and acks come back at the rate at which the bottleneck delivered the earlier segments. Jacobson called this the **ack clock**: one packet enters the network when another one leaves it.

## Slow start

At the start of a connection there are no acks to set the pace, and no idea of how much fits. The sender begins with a small window and grows it fast: every ack adds one segment. Whoever sent 10 gets 10 acks and moves to 20, then to 40. The window doubles every round trip, and this phase is called **slow start**. The name compares it with what was done before, which was to send the receiver's entire window at once.

The initial window was 1 segment in 1988. Today it is 10, per RFC 6928. With 1,460-byte segments, a page of 100 thousand bytes is 69 segments, and it leaves in three round trips: 10, 20, and 40. A link ten times faster does not change that count. For small files, what matters is the round trip.

Slow start ends with a loss, or when the window reaches a limit, `ssthresh` (the *slow start threshold*). At first there is none: the first loss gives it a value.

## Up by one, down by half

A loss says the window went past what fits. The sender records half of what was in flight in `ssthresh`, with a minimum of 2 segments, brings the window down to it, and changes its attitude: now it adds **one segment per round trip**, not one per ack. This is **congestion avoidance**. When it loses again, it halves again.

On the path from the previous figure, starting from 1 to keep the arithmetic small:

| Round trips | cwnd | ssthresh | What happens |
|---|---|---|---|
| 1 to 6 | 1, 2, 4, 8, 16, 32 | none | Slow start. At 32 the queue overflows. |
| 7 to 22 | 16, 17, 18, and so on up to 31 | 16 | One more at a time. From 21 on the queue grows, and at 31 it overflows. |
| 23 onward | 15, 16, 17 | 15 | The cycle starts over. |

```figure cwnd-sawtooth
The congestion window, one round trip at a time. Stop anywhere, cause a loss or a timeout, and compare the drop.
```

The sawtooth is not a defect. The path changes as other connections start and finish, and the only way to learn that space opened up is to try using it. Shrink the queue in the figure and see the price: without one, every halving leaves the path idle until the window climbs back. The example is idealized, because a real connection loses several segments when slow start overflows.

## When loss shows up

The sender learns about a loss in two ways, and they do not mean the same thing. Three duplicate acks prove that segments are still arriving at the other side, just with a hole. The network is full but working, and half is enough. This is the previous chapter's fast retransmit, and because it does not stop everything, it is paired with **fast recovery**.

A timeout is silence. Nothing came back for a whole RTO, the acks stopped, and the clock that set the pace is gone. `ssthresh` still becomes half, but the window goes back to **1 segment**, and slow start begins again. Cause both at the same point of the figure and compare how much of the path each one leaves unused.

The rule has a hole in it: it reads every loss as a full queue. On a bad radio link, a segment can be lost to interference, and the sender cuts its window for no reason. That is another reason for Wi-Fi to retransmit on its own, before TCP notices.

## Why it is fair

Adding slowly and cutting in half has a name, **AIMD** (*additive increase, multiplicative decrease*), and it solves a problem that does not seem to be its own: sharing the link. Two flows do not know each other and agree on nothing. Suppose one carries 4 segments per round trip and the other 24, on a link of 30.

While there is no loss, both add 1, and the difference between them stays at 20. On a loss both fall to half, and the difference falls too: 10, then 5, then 2.5. If each one subtracted a fixed amount instead of dividing, the difference would never change.

```figure aimd-fairness
Two flows on one link. Start anywhere: rising together and halving brings both to an equal share.
```

The fairness holds between flows with the same round trip. A flow with a 20 ms round trip adds a segment five times faster than one with 100 ms, and ends up with most of the link. It is also per connection, not per person: a program that opens six connections takes six shares.

## After Reno

What you have seen so far is **Reno**, standardized in RFC 5681. It aged badly on fast, long paths. At 1 Gbit/s with a 100 ms round trip, some 8,560 segments of 1,460 bytes fit. After a loss, Reno needs 4,280 round trips to regain the half it gave up, about 7 minutes, and a single loss in that time starts the count over.

**CUBIC** (RFC 9438), the default in Linux, Windows, and macOS, cuts to 70% instead of 50% and returns along a cubic curve: it climbs fast, stays nearly still around the window where it lost, and only then risks more. The curve depends on time, not on how many round trips went by. On the same path, it is back at the old window in about 19 seconds.

Both react only to loss, so they fill any queue they find. When the router has too much memory, the queue turns into delay: 1 MB sitting in front of a 10 Mbit/s link is 0.8 s of waiting for everyone, with nothing lost. The problem is called ***bufferbloat***. Two ways out are in use today. With **ECN** (RFC 3168), the router marks the datagram instead of dropping it, and the sender cuts its window as if it had lost one, without having to retransmit. Google's **BBR** does not wait for loss: it measures the delivery rate and the smallest round trip, and tries to keep only the product of the two in flight.

## Try it

Open the Pocket Network on Bottleneck. All 21 discards happen at 86 ms, on the way out of r1, and then comes one second of silence per hole. The course's stack has no `cwnd`; the optional piece `CongestionControl`, at the bottom of the sidebar, is your chance to write it. Once it passes its tests the connection uses it, and the same scenario ends in 5.5 seconds, with 5 losses.
