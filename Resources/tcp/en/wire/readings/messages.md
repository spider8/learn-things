
## One packet asks, another answers

TCP spends three segments before the first useful byte. For a question that fits in one packet, that is too much. ICMP and UDP do without a connection: one packet goes and, with luck, another one comes back.

The luck is the programmer's problem. Nothing guarantees that the question arrived or that the answer will, so whoever asks needs three things: a **number** in the question, to recognize the answer; a **clock**, to know when to stop waiting; and permission to ask again, because the first question may have been answered and only the answer got lost.

## Ping

A ping is an ICMP message of type 8, and the answer is the same message with type 0. The identifier says which program asked and the sequence says which of its questions it is. The data come back as they went, and many programs write the time of departure there, so as not to have to remember it.

Whoever answers is the system, not a program. So a ping that comes back proves that the packet reached the computer and that the computer is on. It does not prove that the web server there is alive. And a ping that does not come back may just have been thrown away by a firewall.

## A map made of errors

Every router takes 1 from the TTL, and the one that brings it to zero throws the packet away and writes to the sender: ICMP type 11, time exceeded. The message is signed with the router's address.

Traceroute abuses this. It sends a ping with TTL 1, which dies at the first router. Then one with TTL 2, and so on, until the answer is that of the destination itself. In the full path, **Traceroute** finds r1, r2 and web, one per ping.

How does ana know which ping died? The error comes from r1, not from web, and r1 does not know what a ping is. But every ICMP error **quotes** the beginning of the packet that caused it: its IP header and the first 8 bytes after it. In a ping, those 8 bytes are exactly the ICMP header, with the identifier and the sequence. In TCP and UDP, the first 4 are the ports. It is enough to find who should be told.

## Names

Nobody types 192.168.7.10. The **DNS** turns names into addresses, and the question goes in a UDP datagram to port 53.

The name does not travel with dots. Each part goes after a byte with its size, and a zero ends it. And as the answer repeats the name of the question in each record, there is a way to save: two bytes that mean "the rest is over there".

```figure dns-name
A DNS answer with one address. Step through it to see how a program walks over the names and where the pointer goes.
```

The pointer is recognized by its first two bits, both on. It is possible because the size of a part goes up to 63, and in a size these two bits are always off.

A program that only wants the address does not need to follow the pointer. It needs to know that the name ends there, two bytes later. Each record brings the size of its data, and that is what lets you skip a type you do not know: when IPv6 arrived, the old programs went on working, jumping over records they had never seen.

## The answer from someone else

The DNS answer comes in a datagram, and anyone can send a datagram. If one arrives with the right port and the right `id`, the program believes it. For whoever is not in the way and cannot read the question, the only option is to guess 16 bits of `id` and the source port, and that is why programs draw both at random. For whoever is in the way there is no guess to make. The protection then is to sign the answers, as DNSSEC does, or to encrypt the conversation, as DNS over HTTPS does.

