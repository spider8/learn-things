## A letter in three envelopes

Three machines on this course's network matter for now. **ana** is the client, **web** is the server, and **r1** is the router between them. ana and r1 share a local network, the `lan`; r1 and web are joined by another link, the `wan`. That is why r1 has a network card on each side: `eth0` on the lan and `eth1` on the wan. It is ana's **gateway**, the machine ana hands anything bound outside the lan.

Three abbreviations appear before they are explained in depth. An **IP** address says where a machine is on the internet, and it holds from end to end. A **MAC** is the address of a network card, and it only works within one link. The **TTL** is a counter that every router lowers, so that a lost datagram does not circulate forever.

In the Handshake scenario, the program on ana writes 24 bytes to web. Those bytes do not travel alone. Each layer of the stack wraps what it received from above in its own envelope, writes down what it needs to know on the outside, and hands it to the layer below. On the other side, each layer opens its envelope and passes the contents upward.

```figure layer-envelopes
The application's 24 bytes inside a TCP segment, inside an IP datagram, inside an Ethernet frame. Switch links to see what changes when r1 forwards the datagram.
```

Each envelope has its own name. TCP builds **segments**, IP builds **datagrams**, Ethernet builds **frames**. When someone says a packet was lost, it helps to ask at which layer: in the pocket network, what disappears on the wire is always a frame, taking everything inside with it.

## Who opens each envelope

The three envelopes have different scopes, and that is what makes the separation worthwhile.

- An Ethernet frame exists only on a single link. ana's frame travels to r1 and ends there. To continue across the wan, r1 builds a brand-new frame with eth1's MAC as source and web's MAC as destination.
- An IP datagram travels end to end, from 10.0.0.2 to 192.168.7.10. r1 reads the destination address, subtracts 1 from TTL, and places the datagram inside the new frame. A real IPv4 header also has a checksum, which covers the TTL and so is recomputed at every hop; the rest does not change.
- A TCP segment is opened only at the endpoints. r1 never looks at ports, sequence numbers, or window sizes: to r1, the segment is opaque payload.

This split explains why the router is simple and TCP is intricate. Nodes in the middle only need to know where to forward. Guaranteeing that bytes arrive intact and in order belongs to the two endpoints, the only ones that know what is being transmitted.

Why not guarantee delivery on each link and spare the endpoints? Because it would not be enough. r1 can receive the whole frame and then drop the datagram because its queue filled up, or damage a byte in its own memory. No link saw an error, and web did not get what ana sent. Only the endpoints can check, and since they have to check anyway, a guarantee in the middle is duplicated work. A link can still help: Wi-Fi retransmits a frame lost in the air, because waiting for the endpoint to notice would cost more. That is performance, not a guarantee. This is the **end-to-end** argument, from a 1984 paper by Saltzer, Reed, and Clark.

In the pocket network, headers are objects. On a real card they are bytes at fixed positions, and ana's first SYN would look like this. Each IP and TCP row is 32 bits wide, as in the RFC drawings:

```figure tcp-header-bytes
ana's first SYN, byte by byte. Tap a field to see what it says and who reads it; past r1, only the MACs, the TTL and the IP checksum change.
```

Switch links and compare. Both MACs change, because it is a different frame. In IP, the TTL goes from `40` to `3F` (64 and 63 in hexadecimal), and so does the checksum, which covers the TTL. The 20 bytes of TCP are identical: r1 had no reason to look at any of them. The padding at the end is there because Ethernet does not accept a frame with less than 46 bytes of payload, and a SYN without data has only 40.

## The stack pieces, top to bottom

The stack you will build has six pieces. Each lives at one layer and talks only to its neighbors.

- `ByteStream`: the queue between the application and TCP. Each end of a connection has two, one outbound and one inbound: what ana writes to its outbound stream reappears, byte for byte, in web's inbound stream.
- `Reassembler`: inside TCP on the receiving side. Puts out-of-order substrings back together and pushes them to `ByteStream` in order.
- `TCPReceiver`: turns arriving segments into substrings for `Reassembler` and replies with ack and window.
- `TCPSender`: reads the outbound `ByteStream`, slices it into segments, tracks what is in flight, and retransmits losses.
- `NetworkInterface`: the boundary between IP and Ethernet. Wraps datagrams in frames and uses ARP to discover the next hop's MAC address.
- `Router`: the IP layer, running only on r1. Decides which interface each datagram leaves through.

The diagram below shows where each piece runs, and the path the 24 bytes take through them. Both endpoints have a sender and a receiver because a connection carries bytes in both directions.

```figure layers-by-machine
The 24 bytes go down ana's layers, climb only as far as IP in r1, and climb all of them in web.
```

The glue connecting the pieces belongs to the course and stays fixed: the connection pairing sender and receiver (CS 144's `TCPPeer`), hosts, links, and the virtual clock. Hosts have no router: they only check whether a destination is on their own subnet or goes to the gateway, and that glue is part of the course too.

## Why so many layers

Each layer stays oblivious to the others. `TCPSender` receives a `transmit` callback and never knows whether messages travel over Ethernet, radio, or carrier pigeon. `NetworkInterface` does not know there is a TCP segment inside the datagram. That isolation lets the course swap any single reference piece for yours while everything else keeps running: if the network breaks, you can see exactly which layer caused it.

The cost is overhead. On a real Ethernet link, a frame carries at most 1,500 bytes of datagram, a limit called the **MTU** (*maximum transmission unit*). Subtracting 20 bytes for IP and 20 for TCP leaves 1,460 bytes for data, the **MSS** (*maximum segment size*). In the pocket network, the per-segment limit is a round number: `MAX_PAYLOAD_SIZE`, 1,000 bytes. That is why the 3,000 bytes in Mid-stream loss travel as three segments.

The cost is nearly the same for a full segment and for an empty one. Besides the headers, the card sends 8 bytes of preamble before the frame and 4 of CRC after it, and leaves a gap of 12 before the next one. That is 78 bytes of wire per segment, not counting the data.

```figure mss-overhead
How much of the wire is data: drag the segment size. The headers cost the same for 1 byte as for 1,460.
```

A full segment puts 94.9% of the wire to use. A 1-byte segment manages 1.2%, because it also carries 5 zero bytes to bring the frame up to the minimum. That is why a real TCP gathers small writes before sending, as the chapter "What a real TCP adds" shows.

## Try it

Open the Pocket Network on the Handshake scenario and follow the first SYN. It leaves ana inside a frame addressed to r1's MAC, arrives at r1, and leaves again via eth1 inside a new frame addressed to web's MAC. The datagram is identical at both ends except TTL drops from 64 to 63. The segment inside did not change a single bit.
