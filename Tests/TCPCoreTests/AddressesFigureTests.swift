import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// The figures' addresses, times and routes are the ones the pocket network produces.

private func reference(_ scenario: String) async throws -> Simulation {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let sim) = await runner.run(scenario: scenario) else { throw NotFinished() }
    return sim
}

private struct NotFinished: Error {}

@Test func interfacesFigureShowsTheSimulatedNetwork() async throws {
    let topology = try await reference("handshake").topology
    let real = topology.nodes.flatMap { node in
        node.ifaces.map { AddressesFigures.Interface(node: node.name, name: $0.name, ip: $0.ip, mac: $0.mac, link: $0.link) }
    }
    #expect(Set(real) == Set(AddressesFigures.network))
    #expect(real.count == AddressesFigures.network.count)
}

/// The scenario's frames among ana, r1 and web, without bia's, against the figure's.
@Test(arguments: [("handshake", Delivery.Case.first), ("handshake", .second), ("roteamento", .nobody)])
func deliveriesHappenInTheNetwork(scenario: String, chosen: Delivery.Case) async throws {
    let sim = try await reference(scenario), delivery = Delivery.of(chosen), lanes = ["ana", "r1", "web"]
    let span = delivery.moments[0].time...delivery.moments.last!.time
    func ours(_ frame: Frame) -> Bool {
        let ips = [frame.arp?.senderIp, frame.arp?.targetIp, frame.ip?.src, frame.ip?.dst].compactMap(\.self)
        return chosen == .nobody ? ips.contains { ["10.0.0.2", "172.16.0.2"].contains($0) } : true
    }
    let sends = sim.events.filter { $0.kind == .send && span.contains($0.t) && ours(sim.frames[$0.frame!]) }.prefix(delivery.frames.count)
    #expect(sends.count == delivery.frames.count)
    for (event, drawn) in zip(sends, delivery.frames) {
        let frame = sim.frames[try #require(event.frame)]
        #expect(event.t == drawn.sent && event.node == lanes[drawn.from])
        switch drawn.content {
        case .request(let ip): #expect(frame.arp?.op == "request" && frame.arp?.targetIp == ip)
        case .reply(let ip, let mac): #expect(frame.arp?.op == "reply" && frame.arp?.senderIp == ip && frame.arp?.senderMac == mac)
        case .datagram(let name): #expect(name == "SYN" ? frame.tcp?.kind == .syn : frame.tcp?.len == 24 && frame.tcp?.flags.contains("FIN") == true)
        }
        // The frame ana sends to r1 and the one r1 sends to web reach whom the figure says.
        let arrival = sim.events.first { $0.kind == .arrive && $0.frame == event.frame && $0.node == lanes[drawn.to] }
        #expect(arrival?.t == drawn.arrival)
    }
    for (ip, mac) in Delivery.macs { #expect(AddressesFigures.network.contains { $0.ip == ip && $0.mac == mac }) }
}

private struct Desks: Decodable { let t: Int, known: [[String]], waiting: [Int] }

/// The tables and queues, with the course's `NetworkInterface` and `Router` at the same instants.
@Test(arguments: Delivery.Case.allCases)
func desksFollowTheInterfaces(chosen: Delivery.Case) throws {
    let delivery = Delivery.of(chosen), start = delivery.moments[0].time
    let real: [Desks] = try StackScript().run("""
    const flying = [], log = [], isp = \(chosen == .nobody);
    let now = 0;
    const wire = (delay, to) => frame => { if (to) flying.push({ at: now + delay, to, frame }); };
    let ana, eth0, eth1, eth2, web;
    ana = new NetworkInterface('ana', '\(Delivery.macs["10.0.0.2"]!)', '10.0.0.2', f => wire(1, eth0)(f));
    eth0 = new NetworkInterface('eth0', '\(Delivery.macs["10.0.0.1"]!)', '10.0.0.1', f => wire(1, ana)(f));
    eth1 = new NetworkInterface('eth1', '\(Delivery.macs["192.168.7.1"]!)', '192.168.7.1', f => wire(20, web)(f));
    eth2 = new NetworkInterface('eth2', '02:00:00:00:00:21', '172.16.0.1', () => {});
    web = new NetworkInterface('web', '\(Delivery.macs["192.168.7.10"]!)', '192.168.7.10', f => wire(20, eth1)(f));
    const router = new Router([eth0, eth1, eth2]);
    router.addRoute('0.0.0.0', 0, '172.16.0.2', 2);
    router.addRoute('10.0.0.0', 24, null, 0);
    router.addRoute('192.168.7.0', 24, null, 1);
    const go = () => ana.sendDatagram({ src: '10.0.0.2', dst: isp ? '8.8.8.8' : '192.168.7.10', ttl: 64, payload: {} }, '10.0.0.1');
    const known = l => l.flatMap(n => [...n.arpCache.keys()]).sort(), waiting = l => l.flatMap(n => [...n.waiting.values()].flat()).length;
    const times = isp ? [50, 1050, 3050] : [0, 84], last = \(delivery.moments.last!.time);
    for (now = 0; now <= last; now++) {
      if (now) for (const n of [ana, eth0, eth1, eth2, web]) n.tick(1);
      while (flying.length && flying[0].at <= now) { const { to, frame } = flying.shift(); to.recvFrame(frame); router.route(); }
      if (times.includes(now)) go();
      log.push({ t: now, known: [known([ana]), known([eth0, eth1, eth2]), known([web])], waiting: [waiting([ana]), waiting([eth0, eth1, eth2]), waiting([web])] });
    }
    return log;
    """)
    for moment in delivery.moments {
        let desk = try #require(real.first { $0.t == moment.time })
        #expect(desk.known == moment.known && desk.waiting == moment.waiting, "\(chosen), \(moment.time) ms")
    }
    #expect(start <= real.count)
    for lang in AppLanguage.allCases { #expect(Delivery.notes(chosen, lang).count == delivery.moments.count) }
}

@Test func routesFigureChoosesLikeTheRouter() async throws {
    let sim = try await reference("roteamento")
    let table = sim.topology.routes.map {
        AddressesFigures.Route(prefix: $0.prefix, length: $0.length, interface: "eth\($0.iface)", nextHop: $0.nextHop)
    }
    #expect(table == AddressesFigures.routingTable)

    // Every set of connected routes, against the course's `Router`.
    struct Hop: Decodable, Equatable { let iface: String, hop: String }
    let script = try StackScript(), routes = AddressesFigures.routingTable + AddressesFigures.experiments
    let destinations = AddressesFigures.destinations + ["172.15.255.255", "192.168.16.1", "192.168.15.1", "10.0.1.3"]
    for mask in 0..<(1 << routes.count) {
        let enabled = routes.enumerated().filter { mask >> $0.offset & 1 == 1 }.map(\.element)
        let adds = enabled.map { "r.addRoute('\($0.prefix)', \($0.length), \($0.nextHop.map { "'\($0)'" } ?? "null"), \($0.interface.last!));" }.joined()
        let real: [Hop?] = try script.run("""
        const r = new Router([]); \(adds)
        return \(destinations.debugDescription).map(d => { const m = r.match(ipToNumber(d)); return m && { iface: 'eth' + m.interfaceNum, hop: m.nextHop ?? d }; });
        """)
        let drawn = destinations.map { destination in
            AddressesFigures.winner(for: IPv4.number(destination), among: enabled).map { Hop(iface: $0.interface, hop: $0.nextHop ?? destination) }
        }
        #expect(drawn == real, "\(enabled.map(\.name))")
    }
}
