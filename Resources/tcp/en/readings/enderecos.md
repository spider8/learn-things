## Three addresses, three questions

A segment traveling from ana to web carries three kinds of address, and each answers a different question.

- **MAC**: which network card on this link. It is 48 bits long, written like `02:00:00:00:00:02`. It only has meaning between neighbors sharing the same wire.
- **IP**: which machine anywhere on the network. It is 32 bits long, written like `10.0.0.2`. It rides inside the datagram from start to finish.
- **Port**: which conversation inside that machine. web listens on port 80; ana's connection leaves from 50000. A connection is identified by all four numbers together: IP and port on each side.

Here are the addresses in the pocket network:

```figure pocket-interfaces
r1 has one interface on each network: eth0 on the lan with ana and bia, eth1 on the wan with web, eth2 toward the ISP. Each interface has its own IP and its own MAC.
```

Notice that r1 has three IP addresses and three MACs, one pair per interface. A router does not have "an" address: it has one on each network it connects.

Why not a single address? A MAC is **flat**: the card leaves the factory with it, and it says nothing about where the card is. If the whole world delivered by MAC, every router would need one row for every card in existence. An IP address is **hierarchical**: the top bits name the network, and a single route for `192.168.0.0/16` sums up 65,536 addresses. The reverse does not work either. A card that was just plugged in has no IP yet, and what it compares against every passing frame is the MAC. The two complete each other: the IP says where the datagram is going, and the MAC says which neighbor picks up the frame right now.

## On my network or not?

An IP address has two parts. The top bits identify the network; the rest identify a host within it. The number of network bits is the **prefix length**, written after a slash. Hosts in the pocket network use /24: in `10.0.0.2/24`, the first 24 bits (`10.0.0`) are the network and `.2` is ana.

Before sending any datagram, a host compares the destination prefix against its own.

- ana to bia: `10.0.0.3` is on the same network. The next hop is bia itself.
- ana to web: `192.168.7.10` is on another network. The next hop is the gateway, `10.0.0.1`, which is r1.

Here is the point that trips people up most at first: **ana needs r1's MAC, not web's.** The datagram stays addressed to 192.168.7.10, while the Ethernet frame carrying it goes to 02:00:00:00:00:01. web is not on the LAN; a frame carrying web's MAC would sit on a wire where nobody owns that address. r1 is the one that delivers the datagram to web, inside a fresh frame on the wan.

## ARP: from IP to MAC

ana knows the next hop's IP, but Ethernet delivers only by MAC. ARP bridges the gap with a broadcast question and a direct answer. In the Handshake scenario, the conversation starts like this:

```figure arp-before-syn
The first SYN waits for two ARP questions. Play it and watch each interface's table and queue; then send the next segment.
```

While waiting for the reply, the datagram sits in an interface queue. Afterward, the IP–MAC pair stays cached for 30 s, so subsequent frames leave immediately: ana's later segments take 21 ms to reach web, compared to 63 ms for the initial SYN.

The pocket network's LAN is a **hub**: every frame reaches everyone plugged into it. bia receives ana's request and learns ana's MAC for free, because our interface learns from every ARP frame it hears. (RFC 826 is stricter: non-target hosts only update entries they already had rather than inserting new ones; this stack follows CS 144 and caches all of them.) Frames addressed to another MAC reach bia and are ignored. That is what happens to r1's reply: it passes by bia, but it is addressed to ana's MAC, and bia's interface discards the frame without reading the ARP inside. So bia does not learn r1's MAC. The same holds the other way around: in the Routing scenario, ana still has to ask for 10.0.0.1 even after bia already asked.

A wired network today almost never has a hub. In its place sits a **switch**, which reads the source of each frame and notes which port that MAC lives on. Once it knows the destination, it sends the frame out that port alone; broadcasts and unknown destinations still go out all of them. With a switch on the lan, bia would hear ana's question and never see r1's reply.

ARP does not check who is answering. Any neighbor can say "10.0.0.1 is me," and ana starts handing it everything meant for r1. The attack is called **ARP spoofing**, and a switch does not stop it. It is one of the reasons to encrypt a conversation end to end, as TLS does: the local network promises nothing about who is on it.

An unanswered request lives for 5 s. After that, the interface gives up, drops the waiting datagrams, and asks again on the next send. That is the figure's "Nobody answers" case.

## The router and longest-prefix match

r1 decides using its routing table. Each entry says: destinations matching this prefix leave via this interface toward this next hop. When next hop is empty, the network is directly attached and the next hop is the destination itself.

The prefix length counts **bits**, not the numbers between dots. With /24 the two agree, because 24 bits are exactly three numbers. With 172.16.0.0/12 they do not: the 12 fixed bits are the 8 of 172 and only the first 4 of 16, and the other 20 are free. The block runs from 172.16.0.0 to 172.31.255.255.

| Destination | First 12 bits | Bits that differ | Matches 172.16.0.0/12? |
|---|---|---|---|
| 172.31.255.254 | `10101100 0001` | none | yes |
| 172.32.0.1 | `10101100 0010` | 11 and 12 | no |
| 172.15.255.255 | `10101100 0000` | 12 | no |

In code, the comparison is one line: `(destination ^ prefix) >>> (32 - n) === 0`. The XOR leaves a 1 in every bit that differs, and the shift throws the free bits away. The three destinations in the table leave 0, 3, and 1, and only 0 is a match. /0 needs its own case: it matches everything, but in JavaScript shifting by 32 bits is the same as shifting by 0, so the formula would compare the whole address.

```figure longest-prefix
The destination against each route, bit by bit. Flip the destination's bits or turn a route off: the match with the most fixed bits wins.
```

Destination 192.168.7.10 matches three entries: /0 (which matches everything), /16, and /24. The **longest prefix** wins, the /24, because it is the most specific: /16 describes a broad block, while /24 describes this exact subnet. Insertion order does not matter, and r1's table is intentionally out of order. A router that stops at the first matching entry sends web's traffic out eth2 to the ISP.

By contrast, 8.8.8.8 matches only /0. r1 sends it out eth2, and ARP asks for the MAC of 172.16.0.2 (the next hop), not 8.8.8.8. Nobody replies, so ana's SYN waits in r1's queue until the ARP request expires.

At every hop, the router subtracts 1 from TTL. A datagram arriving with TTL 1 is dropped rather than forwarded with 0. Without that rule, a misconfigured table looping packets in a circle would flood the network forever.

r1 drops in silence, as in CS 144. A real router tells the source with an **ICMP** message, IP's protocol for notices: *Time Exceeded* when the TTL runs out, *Destination Unreachable* when there is no route. The `traceroute` program discovers the path by triggering the first one on purpose, and it shows up in the last chapter of this part.

r1's table came ready-made, but in a real router every row has one of three origins. A **connected** route is born with the interface's IP: whoever configures 10.0.0.1/24 on eth0 has already said that 10.0.0.0/24 is there. A **static** route is written by a person, and the default route usually is one. A **learned** route comes from other routers through a protocol: OSPF inside an organization, BGP between one and another.

## Try it

Open the Pocket Network on the Routing scenario. bia reaches web through the /24 route while ana tries 8.8.8.8 through the default route: r1's ARP request leaves eth2 and is lost because no one is on the other side.
