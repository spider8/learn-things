## The path is not a wire

The pocket network has one router, and any address in it can reach any other. Between your home and a server there are ten or more routers, and hardly any of them is yours. They do not open TCP's envelope, with one exception, but they change what you need to know to make sense of a connection that fails. This chapter shows what the path does to your datagrams.

## A whole house behind one address

IPv4 has 2³² addresses, about 4.3 billion, and there are more devices than that. The way out was to set aside blocks that any network may use on the inside without asking anyone: `10.0.0.0/8`, `172.16.0.0/12`, and `192.168.0.0/16` (RFC 1918). The price is that they repeat in millions of homes, and no router on the internet knows the way to them. ana's 10.0.0.2 can send a SYN out, but the answer would have nowhere to return to.

The home router solves this with **NAT** (*network address translation*). It has one public address, say 203.0.113.5, and replaces the source of every outgoing datagram with its own. Replacing the IP alone is not enough: if ana and bia both use port 50000, the answers would look the same, and the router could not tell whose they are. So it replaces the **port** too, and writes one row per conversation in a table.

```figure nat-table
Two conversations with the same port leave on different ones. Try to get in from outside: with no row in the table, there is nobody to deliver to.
```

This is the exception: to replace the port, the router has to open TCP's envelope, which was not addressed to it. TCP's checksum covers the ports and the IP addresses, so the router redoes that one as well, on top of the IP checksum.

The table has two consequences you meet in daily life. Only someone inside can start a conversation, because the row is born with the first datagram that leaves. Anyone who wants a server at home writes a permanent row by hand, called **port forwarding**. And a row with no traffic is erased after a while. An idle connection dies there with no FIN and no RST, and the two ends find out only when they try to speak; that is why programs that stay quiet for long send a sign of life now and then.

## Who tells you when something goes wrong

IP does not promise delivery, but it has a way to complain. **ICMP** travels inside an IP datagram, like TCP, and carries a type, a code, and the beginning of the datagram that caused the problem. That beginning includes the ports, which is how ana knows which of its conversations failed. *Destination Unreachable* says there is no way to get there, *Time Exceeded* says the TTL ran out, and the pair *Echo* and *Echo Reply* is what `ping` uses.

`traceroute` turns the second one into a tool. Nobody records the path of a datagram, so it provokes a notice from each router: it sends one datagram with TTL 1, then another with 2, then 3. Whoever drops it is supposed to say so, and the notice carries the address of its sender.

```figure traceroute-ttl
Raise the TTL one by one: each router that drops the packet says who it is.
```

The last step needs a different notice, because the destination does not drop on TTL. On the Mac, `traceroute` sends UDP to a port nobody should be listening on, starting at 33434, and the destination answers *Port Unreachable*. Read the output with care. A line with `*` is a router that chose not to answer, not an outage. A router that takes longer than the one after it just leaves the notices for last, after forwarding everyone else's traffic.

## When the envelope does not fit through the door

Every link has its MTU, the largest datagram it carries. On Ethernet it is 1,500 bytes, but a VPN tunnel usually takes about 1,420, because the rest is used by the tunnel's own envelope. What happens when a 1,500-byte datagram reaches that link?

IPv4 lets the router split it into **fragments**, each with its own IP header. Of the 1,480 bytes of content, 1,400 go in the first and 80 in the second, and only the destination puts them back together. It works, but it is expensive: if one fragment is lost, the whole datagram is lost, and TCP retransmits all of it.

So TCP would rather find the right size. It marks its datagrams with the **DF** bit (*don't fragment*), which forbids splitting. A router that cannot pass one along drops it and sends an ICMP notice with the MTU of the next link (RFC 1191). ana reads 1,420, takes off 40 for the headers, and starts sending segments of 1,380 bytes. IPv6 works only this way: no router ever fragments.

The mechanism depends on the notice, and some firewalls drop all ICMP as a precaution. The result is a failure that is hard to recognize. The handshake gets through, because its segments are small, the short request gets through, and the first full segment vanishes without a word. ana retransmits the same size until it gives up. A connection that opens and then freezes on the first large piece is almost always this.

## Two services that come before the SYN

ana already knew its own address and web's, because the pocket network writes both in code. Your computer finds out both by asking.

**DHCP** answers who am I. A computer that has just joined the network has no IP, so it sends a *DHCPDISCOVER* from 0.0.0.0 to 255.255.255.255, everyone's address. The server, at home almost always the router, offers an IP with a *DHCPOFFER*, the computer asks for it with a *DHCPREQUEST*, and it gets a *DHCPACK*. Along come the mask, the default route, the DNS server, and a deadline, after which it has to renew.

**DNS** answers where the other one is. It turns `example.com` into an IP, almost always with one question and one answer over UDP, on port 53. No server knows every name: the root points to whoever looks after `.com`, which points to whoever looks after `example.com`. Each answer says for how many seconds it may be kept, and that memory is what saves walking the whole path again. Without it, a new site costs at least one round trip before the first SYN.

## Try it

In Terminal, `ipconfig getifaddr en0` shows your Mac's address on Wi-Fi, which should be in one of the three private blocks. Then run `traceroute -n example.com`: the first line is your own r1, and the ones after it are routers that do not know the address you just saw.
