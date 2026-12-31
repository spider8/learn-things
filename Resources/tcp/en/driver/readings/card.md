
## Below the last layer

The layers of the stack end in Ethernet, and Ethernet ends in a list of bytes. Someone still has to put that list on the cable. That someone is the **network card**, which is a small computer with its own processor, and who talks to it is the **driver**.

The two do not share functions, and one cannot call the other. What they share is memory. The card reads and writes the computer's memory by itself, while the processor does something else, and that is called **DMA**, direct memory access. The whole conversation is about who may touch which piece of memory at each moment.

In this course the card is simulated, and the driver you write runs against it in the app. The card has a processor of its own time, its own queues and its own defects, and it follows the design of **virtio-net**, the card that virtual machines see.

## The ring

Between the two there is an array of **slots**, used in a circle. Each slot has a buffer, a length and an owner. The driver fills a slot and changes the owner to the card. The card uses the buffer and changes it back.

```figure descriptor-ring
A send ring with four slots. Play the driver and the card, one move at a time, and see what each of them may do.
```

Each side only writes in the slots that are its own, so no lock is needed. What is needed is order: the owner is the last thing to change, because at that instant the other side may already be reading.

The ring in this course is simpler than the one in the specification. In virtio the slots, the list of what was handed over and the list of what was returned are three separate arrays, and the card may return buffers out of order. The idea, one owner at a time and a field that hands over, is the same, and many real cards use a single array with an ownership bit, as here.

## Sending

To send, the driver posts the frame and **rings the doorbell**: it writes to an address that the card watches. The function returns before anything has gone out. The buffer is still being read, and only becomes free when the card returns it.

So the ring fills up. Memory delivers frames faster than any cable takes them, and with four slots four frames are enough. The driver has nowhere to keep the fifth, and it should not: it tells the layer above to stop, and tells it again when there is room. The frames wait in a queue higher up, where it is still possible to choose which one goes first.

## Receiving

Receiving is stranger, because nobody warns before a frame arrives. When it is at the door there is no time to ask for memory. So the driver hands over **empty** buffers beforehand, and the card fills them.

A frame that finds no empty buffer is lost. The card counts one more discard and goes on, and no layer above receives any notice. The queue of empty buffers is what gives the computer time to be busy with something else: with 8 buffers it can be late by 8 frames.

The card says how many bytes it wrote. That number deserves the same suspicion as any data that comes from outside, because a defect in the card, or a malicious one in a virtual machine, becomes a read outside the buffer. In C that is a security failure. Here it would be a frame with leftovers from another.

## Starting

Before all this the card has to be started. It may be newer or older than the driver, so the two exchange lists of bits: the card shows what it can do, the driver answers with what it understands, and the card confirms. Only then are the settings worth reading. The order is fixed, and each step leaves a bit on in the card's status, so that whoever looks from outside knows where a start that failed has stopped.

