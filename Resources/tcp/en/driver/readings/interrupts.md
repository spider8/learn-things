
## The bell

The card has put a frame in memory, and the processor is running something else. To warn it, the card raises an **interrupt**: the processor drops what it was doing, saves its state, runs a function of the driver, and goes back.

With one frame now and then, this is ideal. The frame is handled within microseconds, and while nothing arrives nothing is spent.

Now fill the cable. A gigabit link carries up to 1,488,095 of the smallest frames per second, one every 672 nanoseconds. If each interrupt cost one microsecond, the processor would already be behind. And it gets worse: interrupts come before everything else, so the computer spends all its time receiving frames and none handling them. The programs that should read them do not run, the queues fill up, and everything received is thrown away. This state has a name, **receive livelock**, and from the outside it looks like a computer that has frozen.

## In turns

The way out is to use the bell only to wake up. When the first frame arrives, the driver turns the interrupt **off** and asks the system for a turn. In that turn it takes frames from the ring one after another, without any bell. When the ring is empty, it turns the interrupt on again and goes back to sleep.

Each turn has a limit, the **budget**. If the driver uses all of it, there may be more frames, but there are also others waiting for the processor. So it asks for another turn and goes to the end of the line, with the interrupt still off.

The result adapts by itself. On a quiet network there is one interrupt per frame, and the answer is immediate. Under load, almost none. In Linux this is called NAPI, and the usual budget is 64 frames.

In the full path, choose **A burst**. web sends 12 pings in a row, and the card interrupts 3 times to deliver them, instead of 12.

## The frame nobody saw

There is one bad moment, at the end of the turn. The driver looks at the ring, sees it empty, and turns the interrupt on. If a frame arrives **between** the look and the turning on, the bell does not ring, because it was off. And the driver does not look again, because it already did.

```figure interrupt-race
The end of a turn, in the two orders. Choose when the frame arrives and see whether anyone notices it.
```

The frame is safe in the ring and will be delivered when the next one arrives. On a network with traffic nobody notices. At three in the morning, that one frame is the answer to someone's request, and it waits for seconds.

The fix is to swap the order: turn it on, and **then** look once more. If something was there, turn it off again and ask for a turn. A frame that arrives before the look is seen by it. One that arrives after finds the bell on. There is no third case.

The same reasoning is in every program that sleeps until it is called: a thread that waits for a queue, a process that waits for a file. First say that you want to be called, then check, then sleep.

