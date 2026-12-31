/// The join of `cust` with `ord`, from chapter 24, measured in the server: how many pages each path
/// touches when `clients` customers come from the outer side.
package struct JoinPages: Sendable {
    package enum Way: CaseIterable, Sendable { case index, hash, merge }

    package let clients: Int
    package let index: Int
    package let hash: Int
    package let merge: Int
    package let chosen: Way

    package static let measured = [
        JoinPages(clients: 1, index: 17, hash: 1277, merge: 18, chosen: .index),
        JoinPages(clients: 11, index: 144, hash: 1277, merge: 125, chosen: .index),
        JoinPages(clients: 100, index: 1293, hash: 1277, merge: 1097, chosen: .index),
        JoinPages(clients: 500, index: 6394, hash: 1278, merge: 5402, chosen: .hash),
        JoinPages(clients: 2000, index: 26195, hash: 1282, merge: 22222, chosen: .hash),
        JoinPages(clients: 10000, index: 130917, hash: 1304, merge: 111042, chosen: .hash),
    ]

    package func pages(_ way: Way) -> Int { way == .hash ? hash : way == .merge ? merge : index }
}
