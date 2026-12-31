<h1 align="center">Networking</h1>

<p align="center"><em>from the card's driver to HTTP, in a pocket network</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
You build, piece by piece, the network of a few computers: the driver of a card, the packets it carries, and a TCP/IP stack.<br>
You watch it run one event at a time: descriptor rings, interrupts, ARP, a router, packet loss, the sliding window, and retransmission.<br>
Then you write an HTTP/1.1 server on top of it, from the request line to chunked responses and connections that stay open.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![Pocket Network in the Mid-stream loss scenario: ana, bia, r1 and web on the map, the event list below, and the state of ana's connection in the inspector](../../screenshots/tcp.png)

## What's inside

- **25 checkpoints with 349 tests**, in four parts. **Build the Driver** has 5 pieces and 56 tests: the ring shared with the card, starting the card, sending, receiving, and polling. **Build the Packets** has 7 pieces and 86 tests: the checksum, Ethernet and ARP, IPv4, ping, UDP, DNS, and the TCP segment. **Build Your Stack** has 6 pieces and 104 tests: the byte queue, the reassembler, the receiver, the sender, the network interface with ARP, and the router. **Build HTTP** has 7 pieces and 103 tests that turn the stack into a web server. You write every piece in TypeScript inside the app, and each one has a reading, hints, and the reference solution.
- **6 optional pieces**, with 71 tests: 4 in **Bits and Bytes**, a warm-up in hexadecimal and masks, and 2 in **Beyond CS 144**, the measured RTO and congestion control. They don't count toward the course's progress.
- **Full Path:** one exchange of `ana`'s computer, from the application to the cable and back, through every layer and the two rings the driver shares with the card, in 6 scenarios and with 4 faults you can switch on.
- **Pocket Network:** two computers on one LAN (`ana` and `bia`), a router (`r1`), a server (`web`), and an ISP that never answers. The engine runs everything on a virtual clock, frame by frame, in 5 lesson scenarios.
- **My pieces:** a switch swaps the reference pieces for yours, each in the last version that passed its tests. The network runs your code, and when it breaks, the app names the piece and the line.
- **Sender & Retransmission:** the same connection from the sending side, with a sequence diagram, a tcptrace-style time × sequence chart, and the sender window.
- **20 chapters:** 2 in each of **Bits and Bytes**, **The Card and the Driver**, and **Protocols in Bytes**, 7 in **Fundamentals**, for the stack, and 7 in **HTTP from Scratch**, for the protocol. Their examples come from the scenarios you can open in the network.
- **52 figures**, 47 in the chapters and 5 in the checkpoints, most of them run by the course's own network: lose any block of a window, close both ends at once, cap a queue and watch the sawtooth, cut a request anywhere, follow a TLS handshake as an eavesdropper sees it.
- **4 challenges:** the whole stack under heavy loss, a slow reader, and two connections at once, each with a deadline on the virtual clock.
- **HTTP Client:** 7 ready-made requests and one you type yourself, sent from `ana` to `web` through the pocket network, with every byte of the answer on screen.
- **English and Brazilian Portuguese:** chapters, statements, hints, test names, and the comments in the starter code exist in both.

## Overview and the stack map

The course opens on the map of your stack, under a card that leads to the first chapter you haven't read or to the next piece. On the left are the layers that run on `ana` and `web`, from the application down to the network interface; in the middle, the router with `r1`'s routing table, and the links with their latency. Under the network interface are the two parts below it, the packets and the driver, with how many pieces you have solved. Each piece is marked as yours (it passes every test), started, or still the built-in one. Below the map, shortcuts lead to the chapters, the labs, and the optional pieces.

![Overview: the stack map of ana and web, r1 in the middle, and the selected piece in the inspector](../../screenshots/courses/tcp/overview.png)

Clicking a piece opens it in the inspector: what you write, the chapter that explains it, its test score, where it runs (`ana`, `bia`, and `web`, or only `r1` for the router), and whether the network is running your version or the reference. From there, **Start this piece** (or **Open checkpoint**, once started) goes to the code and **View in Pocket Network** to a run.

## The card and the driver

The first required part is the lowest one. The network card is simulated: it owns no real hardware, runs on the same virtual clock as the rest of the course, and behaves like a virtio network card, with two rings in memory that it and the driver share. It hands slots back, raises interrupts, and refuses a driver that breaks the agreement.

| # | Piece | What it teaches |
| --- | --- | --- |
| 1 | `DescriptorRing` | a ring of slots that two sides share |
| 2 | `startCard` | waking the card up and agreeing on what each side knows |
| 3 | `FrameTransmitter` | handing frames over, and stopping before the ring overflows |
| 4 | `FrameReceiver` | empty buffers in advance, and a length that may lie |
| 5 | `ReceivePoller` | one interrupt for many frames |

## Protocols in bytes

The second part writes and reads what goes in the frames, byte by byte:

| # | Piece | What it teaches |
| --- | --- | --- |
| 1 | `internetChecksum`, `checksumHolds`, `tcpChecksum` | the 16-bit sum, its carries, and the pseudo-header |
| 2 | Ethernet and ARP | the frame and the address question |
| 3 | The IPv4 packet | 20 bytes, a sum, and where the packet really ends |
| 4 | Ping and traceroute | ICMP: the question, the answer, and the errors along the way |
| 5 | UDP | ports, a length, and a sum |
| 6 | DNS | from a name to an address, with names that point back |
| 7 | The TCP segment | your stack's messages, as they go on the cable |

Whoever has never read hexadecimal can start in **Bits and Bytes**: two chapters and four optional pieces about masks, fields smaller than a byte, and byte order. No part locks the next one, so you can start at any layer.

## Full Path

The same pieces, put together. A run shows `ana`'s layers from the application to the cable, and the player lights one at a time. Between the driver and the card are both rings, 4 slots to send and 8 to receive, with who owns each one, and whether interrupts are on. The frame of the step is drawn byte by byte, and the inspector lists its fields.

![Full Path in the middle of a burst: the driver rings the doorbell with frame 13 in the send ring, three received frames wait in the other, and interrupts are off](../../screenshots/courses/tcp/full-path.png)

The scenarios are **Ping**, **Traceroute**, **DNS**, **A page**, **A long page**, whose frames do not fit in the send ring, and **A burst**, with more frames than there are empty buffers. The faults are interrupts that arrive late, a card that holds the sent buffers, a wrong length, and a bit flipped on the cable. With **My pieces**, everything from the driver to HTTP is the code you wrote.

## Build Your Stack

Each checkpoint has the statement with the contract, a TypeScript editor with syntax highlighting and suggestions after a dot, and the test list. **Run Tests** (⌘↩) runs them. A test is a list of steps ("do this, check that"), and when a step fails the app shows the expected value, the actual one, and the line in your file. When the code does not compile or a test fails, **Explain** asks the Mac's on-device model what went wrong.

![Reassembler checkpoint with its tests passing and the byte tape above the steps](../../screenshots/courses/tcp/checkpoint.png)

In the Reassembler, the byte tape shows, step by step, what your piece wrote and buffered next to what the reference piece would. The inspector switches between the **Reading** (why the piece exists, and its rules) and the **Prompt**. Hints open one at a time, and the solution sits behind a confirmation. Once every test passes, **See the Solution** shows the reference piece, ready to copy or load into the editor.

| # | Piece | What it teaches |
| --- | --- | --- |
| 0 | `ByteStream` | a bounded byte queue |
| 1 | `Reassembler` | out-of-order substrings become a stream |
| 2 | `TCPReceiver` | 32-bit sequence numbers, acks, and window |
| 3 | `TCPSender` | window, timer, and retransmission |
| 5 | `NetworkInterface` | ARP, from IP address to MAC address |
| 6 | `Router` | longest-prefix match and TTL |

The numbering follows [Stanford's CS 144](https://cs144.github.io/), where the idea comes from. Checkpoint 4 of CS 144 measures the real Internet, which a simulated network has no room for.

Two more pieces, in **Beyond CS 144**, are optional:

| # | Piece | What it teaches |
| --- | --- | --- |
| 1 | `RTTEstimator` | an RTO measured from the acks, with Karn's algorithm |
| 2 | `CongestionControl` | slow start, congestion avoidance, and the response to loss |

The Pocket Network uses only the second one: with your `CongestionControl`, the **Bottleneck** scenario ends in 5.5 s of virtual time instead of 22.1 s. There, the headers carry no checksum and the RTO stays fixed; the checksums are in the Full Path.

## Pocket Network

Five scenarios, each with a lesson: **Handshake**, **Mid-stream loss**, **Full window**, **Routing**, and **Bottleneck**. The player moves one event at a time (⌘→ and ⌘←), and a sentence says what just happened. Frames travel along the links, and a lost one stops halfway with an ×.

![Pocket Network at the step where the link drops segment 1001, with the lost frame's Ethernet, IPv4, and TCP headers in the inspector](../../screenshots/courses/tcp/network-loss.png)

The inspector opens the frame of the current step, or any frame you click, layer by layer: Ethernet, ARP or IPv4, and TCP, with the flags, the window, and sequence numbers either relative or as they go on the wire. Below it sit the open connections, sender and receiver side by side: bytes in flight, retransmissions, RTO, ack, window, and bytes delivered.

With **My pieces**, the engine runs the code you wrote instead of the reference: for each piece that has passed all its tests, the last version that passed. Editing a piece never breaks the network halfway; the new code goes in once it passes again. If a piece throws an exception or returns something outside its contract, the run stops there and names the piece, with the line of the exception.

## Sender & Retransmission

The same run, seen from the side sending the data. On the left, the sequence diagram between `ana` and `web`: the lost arrow stops mid-wire, and the time spent waiting for the timer collapses into a break (`≈ 1.0 s quiet`). On the right, the time × sequence chart plots sent segments, retransmissions, the ack staircase, and the window edge.

![Sender & Retransmission in the Mid-stream loss scenario, with the sequence diagram, the time × sequence chart, and the sender window](../../screenshots/courses/tcp/sender.png)

Below sit the sender window in sequence numbers (acked, in flight, room left, lost), the queue of segments waiting for an ack, and the timer: RTO, when it expires, retransmissions in a row, and the next seq. The inspector explains the current moment, such as a timer that expired and the RTO it doubled to.

## Fundamentals

Seven chapters, in order: **Layers and envelopes**, **MAC, IP, and port**, **A full connection**, **Loss, window, and time**, **Congestion control**, **What a real TCP adds**, and **From the pocket network to the internet**. Their examples come from the scenarios, and each chapter ends with a **Try it** that says which scenario to open and what to look for. *What a real TCP adds* compares your stack with the one in your computer: congestion control, checksums, MSS and Nagle, a measured RTO, TIME_WAIT, and header options. The last chapter looks at the path between the two ends: NAT, fragmentation, traceroute, DHCP, and DNS.

## Challenges

Checkpoint tests look at one piece at a time. A challenge runs the whole stack, with your pieces that pass their tests and the reference for the rest, and you win by delivering every byte intact and closing every connection before the deadline. A challenge only counts when it ran with at least one piece of yours.

![Challenges after a run with the reference solutions loaded as your pieces, each with its time against the deadline](../../screenshots/courses/tcp/challenges.png)

| Challenge | Scenario | Deadline |
| --- | --- | --- |
| Burst | `ana` sends 10,000 bytes and five segments in a row are dropped, only on their first pass | 8 s |
| Slow reader | `web` takes 800 bytes at a time and reads 100 every 100 ms, while `ana` sends 12,000 | 20 s |
| Rush hour | `ana` and `bia` each send 20,000 bytes to the same port, with 15% loss | 4 s |
| Lossy link | 64 KB over a link that drops one in five segments, data and acks | 100 s |

Each run is drawn against the deadline next to the reference's time, and **View in network** opens it frame by frame. Drops come from a hash of the frame number, not a random generator, so every run is the same and yours can be compared with the reference. Passing the unit tests and missing a deadline usually means a sender that waits longer than it should.

## HTTP from Scratch

The last required part puts an application on top of the stack. Seven chapters cover the protocol first: **What HTTP is**, **A stream, not messages**, **Inside the request**, **Responses and status**, **Caching and cookies**, **Bytes, HTTP/2, and HTTP/3**, and **HTTPS: TLS under HTTP**. Then seven checkpoints build the server, with the same editor and the same kind of tests:

| # | Piece | What it teaches |
| --- | --- | --- |
| 1 | `parseRequestLine` | the first line of a request, found in a byte stream |
| 2 | `Headers` | name: value fields, one per line, up to the empty line |
| 3 | `RequestParser` | a state machine that joins the line, the headers, and the body |
| 4 | `ResponseWriter` | status line, headers, and body, in that order |
| 5 | `ChunkedBody` | a body in chunks, without knowing its size up front |
| 6 | `HTTPConnection` | one TCP connection, one request, a handler, and the response |
| 7 | `PersistentConnection` | several requests on one connection, where the leftovers of one start the next |

The sequence is inspired by boot.dev's [Learn the HTTP Protocol in Go](https://www.boot.dev/courses/learn-http-protocol-golang), which builds an HTTP/1.1 server from scratch in Go; the course credits it in its first chapter and in the Help menu. There is no real socket here: the bytes the server reads come out of your `Reassembler`, and the bytes it writes leave through your `TCPSender`. A malformed request gets a 400, and a handler that breaks gets a 500. On the pocket network, `web` serves one request per connection; `PersistentConnection` runs in its own tests.

![HTTP Client after GET /stream/5: the request, the raw chunked response, and the five chunks and the trailer that ana read](../../screenshots/courses/tcp/http-client.png)

The **HTTP Client** sends a request from `ana` and shows it next to the raw response, with CRLFs and non-ASCII bytes made visible, and below them what `ana` read: status, fields, the body as text, the chunks and trailers, or an image. The ready-made requests are a page (`GET /`), a POST echo, a 400 the application chooses (`GET /refuse`), a chunked stream with a trailer (`GET /stream/5`), a 150-byte PNG, a 6 KB page that loses a segment on the WAN, and a malformed request. The eighth is the one you type. **My pieces** works here too, the inspector says whose pieces served the answer, and **View in network** opens the same exchange in the Pocket Network.

## How it's checked

The `TCPCoreTests` target of Learn Things has 163 tests, many of them run once per language, that check:

- every checkpoint's reference solution passes all its tests, and its starter code fails on an expectation rather than an exception, the optional pieces included;
- 282 plausible wrong answers, 4 to 22 per checkpoint, each fail at least one test in each language;
- an infinite loop times out only the test it runs in, and a syntax error or an exception points at the student's line;
- the scenarios and the four challenges run with the solutions loaded as student files, the reference wins every challenge, a sender that never resets its RTO misses the Lossy link deadline, and Bottleneck ends at the recorded times, with and without a congestion window;
- the full path reaches the same outcome in both languages in every scenario, each fault has the effect it announces, and a driver that breaks the agreement is stopped by the card;
- the numbers that the chapters and the figures quote come out of the network or of the figure's model;
- the reference server answers every HTTP Client request with the expected status, the student's pieces replace the reference ones inside the server, and the client's parser reports truncated bodies and broken chunks;
- both languages have the same checkpoints, tests, hints, rules, and chapters, the same starter and solution code apart from comments, no Portuguese in the English text, and no English in the Portuguese prose.

```bash
swift test --filter TCPCoreTests
```

Three Node scripts in `tools/tcp/` run the same stack without the app. `check.mjs` runs a checkpoint's tests against the solution and the starter code (prefix the checkpoints of the other parts with `bits/`, `driver/`, `wire/`, `http/`, or `beyond/`), `sim.mjs` runs scenarios and summarizes each run, and `path.mjs` prints a full path event by event:

```bash
node tools/tcp/check.mjs sender -v
```

```bash
node tools/tcp/sim.mjs perda desafio-rush
```

```bash
node tools/tcp/path.mjs dns --faults flip
```

## How it's built

The stack and the network run in JavaScriptCore. The reference pieces are in [`Resources/tcp/js/bits.ts`](../../../Resources/tcp/js/bits.ts), [`driver.ts`](../../../Resources/tcp/js/driver.ts), [`wire.ts`](../../../Resources/tcp/js/wire.ts), [`stack.ts`](../../../Resources/tcp/js/stack.ts), [`http.ts`](../../../Resources/tcp/js/http.ts), and [`beyond.ts`](../../../Resources/tcp/js/beyond.ts), and the engine with its hosts, links, virtual clock, and scenarios is [`net.ts`](../../../Resources/tcp/js/net.ts). The simulated card and the full path are in [`path.ts`](../../../Resources/tcp/js/path.ts). Your TypeScript has its types stripped by Sucrase before it runs, and a watchdog stops infinite loops. Statements, tests, readings, and screen texts live in [`Resources/tcp/en`](../../../Resources/tcp/en) and [`Resources/tcp/pt`](../../../Resources/tcp/pt).

[`Sources/TCPCore`](../../../Sources/TCPCore) runs the network and reads its results: playback, the sender trace, challenge verdicts, and the HTTP message parser. [`Sources/TCPUI`](../../../Sources/TCPUI) has the screens: overview, Full Path, Pocket Network, Sender, Challenges, and HTTP Client. The checkpoint and reading screens are shared with the other build-it courses, in [`Sources/PieceUI`](../../../Sources/PieceUI).
