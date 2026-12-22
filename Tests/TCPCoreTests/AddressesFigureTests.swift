import Testing
@testable import TCPCore
@testable import TCPUI

/// Os endereços, os tempos e as rotas das figuras são os que a rede de bolso produz.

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

@Test func arpFigureFollowsTheHandshake() async throws {
    let sim = try await reference("handshake")
    let sends = sim.events.filter { $0.kind == .send }.prefix(AddressesFigures.handshake.count)
    #expect(sends.count == AddressesFigures.handshake.count)
    for (event, drawn) in zip(sends, AddressesFigures.handshake) {
        let frame = sim.frames[try #require(event.frame)]
        #expect(event.t == drawn.time && event.node == drawn.from && event.link == drawn.link)
        switch drawn.content {
        case .request(let ip):
            #expect(frame.arp?.op == "request" && frame.arp?.targetIp == ip)
            #expect(sim.topology.node(drawn.to)?.ifaces.contains { $0.ip == ip } == true)
            #expect(sim.topology.owner(ofMAC: frame.dst) == nil)
        case .reply(let ip, let mac):
            #expect(frame.arp?.op == "reply" && frame.arp?.senderIp == ip && frame.arp?.senderMac == mac)
            #expect(sim.topology.owner(ofMAC: frame.dst)?.name == drawn.to)
        case .syn(let ttl):
            #expect(frame.tcp?.kind == .syn && frame.ip?.ttl == ttl && frame.ip?.dst == "192.168.7.10")
            #expect(sim.topology.owner(ofMAC: frame.dst)?.name == drawn.to)
        }
    }
    let arrival = sim.events.first { $0.kind == .arrive && $0.node == "web" && $0.frame.map { sim.frames[$0].tcp?.kind == .syn } == true }
    #expect(arrival?.t == AddressesFigures.synArrival)
}

@Test func routesFigureChoosesLikeTheRouter() async throws {
    let sim = try await reference("roteamento")
    let table = sim.topology.routes.map {
        AddressesFigures.Route(prefix: $0.prefix, length: $0.length, interface: "eth\($0.iface)", nextHop: $0.nextHop)
    }
    #expect(table == AddressesFigures.routingTable)
    for destination in AddressesFigures.destinations {
        let expected = try #require(sim.events.first { event in
            event.node == "r1" && event.expectedRoute != nil && event.frame.map { sim.frames[$0].ip?.dst == destination } == true
        }?.expectedRoute, "r1 não recebeu nada para \(destination)")
        let winner = try #require(AddressesFigures.winner(for: destination))
        #expect(expected.route == winner.name)
        #expect(expected.iface.map { "eth\($0)" } == winner.interface)
        #expect(expected.nextHop == winner.nextHop ?? destination)
    }
}
