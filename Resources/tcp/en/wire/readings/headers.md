
## Position is everything

In the pocket network, a frame is an object, and `frame.dst` has a name. On the cable that name does not exist. There is a list of bytes, and the agreement that the first six are the destination.

Below are three frames that left ana's computer or arrived at it in the full path. Click a byte to see which field it belongs to:

```figure frame-bytes
Real frames of the full path, with each layer in one color. Click a byte to see its field, what it is worth and what it is for.
```

Each layer reads its header and hands on the rest without opening it. For Ethernet, the IPv4 packet is just payload. What says how to open it is a field of the layer below: the frame's **type**, `0x0800` for IPv4 and `0x0806` for ARP, and the packet's **protocol**, 1 for ICMP, 6 for TCP and 17 for UDP. Without those numbers, whoever received the bytes would have to guess.

## Where it ends

Knowing where a header begins is easy: right after the previous one. Knowing where the content **ends** takes more care, and each protocol solves it in its own way.

- Ethernet does not say. The card knows how many bytes arrived and that is all.
- IPv4 has the total length, in bytes, and the header length, in words of 4.
- UDP has a length of its own, which repeats what IP already said.
- TCP has only the header length. The data are what is left of the IP packet.

The first line is the one that causes trouble. Ethernet does not carry less than 46 bytes of payload, and completes with zeros. A TCP segment with no data takes 40 bytes with its IP header, so 6 zeros go along. Whoever takes "the rest of the frame" as data delivers 6 zero bytes to the application, in the middle of a page.

And every length that arrives has to be checked. It may be larger than what came, because the packet was cut, or smaller than the header itself, because someone built it to break your program.

## One sum for four protocols

IPv4, ICMP, UDP and TCP use the same arithmetic to notice damaged bytes. Add up the bytes two at a time, as 16-bit numbers. Whatever goes over 16 bits returns to the start and is added again. At the end, flip every bit.

Whoever receives does not need to erase the field and compare. Adding everything up, **with the checksum inside**, gives sixteen ones if nothing changed.

What varies is what goes into the sum:

| Protocol | What the sum covers | Zero in the field |
|---|---|---|
| IPv4 | only its 20 bytes of header | is a value like any other |
| ICMP | the whole message | is a value like any other |
| UDP | pseudo-header, header and data | "I did not compute it" |
| TCP | pseudo-header, header and data | is a value like any other |

The **pseudo-header** is not sent. It is the two IPs, the protocol and the length, which go into the sum so that a segment delivered to the wrong computer does not check there. The chapter What a real TCP adds shows what this sum lets through.

## What a router redoes

A packet from ana to web is the same from end to end, except for a few bytes. At each router the frame is thrown away and another one is made, with new MACs. The TTL loses 1, and because of it the IP checksum is redone. The TCP one is not touched, because the TTL is not in it. No router needs to look at the data.

