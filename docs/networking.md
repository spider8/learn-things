# Networking

The `tcp` course ("Redes" / "Networking"): the student writes, piece by piece in TypeScript, a network
from the driver of a card to an HTTP server. It is the TCP course merged with Rede Lab, a prototype that
taught the lower half with drivers in C on Linux. New network topics and protocols go here.

What cost time is in `docs/gotchas/tcp.md`.

## Decisions

- **No virtual machine in this version.** Everything runs inside the app, in JavaScriptCore, on a
  virtual clock. What Rede Lab did with Linux is simulated or left out.
- **The id stays `tcp`.** Progress, bookmarks, notes and routes depend on it. Only the name changed.
- **The driver is in TypeScript**, like every other piece, so the same editor, tests, hints and "My
  pieces" serve the whole course.
- **Nothing is locked.** A part suggests the next one, and any layer is a place to start.
- **The checksum left the optional pieces.** Every header in bytes needs it. The piece keeps its id, so
  whoever had solved it still has.

## The parts

| Part | Folder | Pieces | Required |
| --- | --- | --- | --- |
| Bits and Bytes | `bits` | 4 | no |
| The Card and the Driver | `driver` | 5 | yes |
| Protocols in Bytes | `wire` | 7 | yes |
| Build Your Stack | (root) | 6 | yes |
| HTTP from Scratch | `http` | 7 | yes |
| Beyond CS 144 | `beyond` | 2 | no |

`Part` in `TCPCore` has the order, the names and where each part lives. Screens, tests and search go over
`Part.allCases`; a new part is a case there and a folder in each language.

## The simulated card

`path.ts` has a card in the style of virtio-net: a status register for the agreement at start-up, a ring
of 4 slots to send and one of 8 to receive, a doorbell, and interrupts the driver can turn off. The card
only touches slots it owns. It checks the driver as it goes, and a driver that breaks the agreement
stops the run with the reason.

It is a model, and leaves out what a real driver has to deal with: memory barriers, DMA mapping, several
queues, and offloads. The ring's statement and the driver's chapter say where it differs.

## Full Path

One exchange of `ana`'s computer, from the application to the cable and back. The run is computed whole and
the screen walks through it, as in the Pocket Network. Each event carries the layer, the direction, the
frame, both rings and the state of the interrupts.

The scenarios (`ping`, `trace`, `dns`, `page`, `book`, `burst`) and the faults (`late`, `hold`, `short`,
`flip`) are in `PathScenario` and `PathFault`. The TCP and HTTP pieces are the ones from the rest of the
course; `wire/tcpbytes` turns their messages into bytes.

`FrameDecoder` reads the frames for the screen. It is written in Swift, apart from the pieces, so a wrong
piece shows up as a wrong frame instead of being read back by its own mistake.

## Left for later

- a mode on a real Linux, with the driver in C;
- labs that need network namespaces: NAT, firewall, VLAN, WireGuard;
- networks that arrive broken, to diagnose;
- the packet X-ray and the compiler suggestions of Rede Lab.
