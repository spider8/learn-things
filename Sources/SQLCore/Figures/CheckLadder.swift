/// Two updatable views stacked, `stock > 0` over `price > 100`, and an `UPDATE` made through the top one.
package struct CheckLadder: Sendable {
    package enum Option: String, CaseIterable, Sendable { case none, local, cascaded }
    package enum Floor: CaseIterable, Sendable { case top, bottom }

    package let top: Option, bottom: Option
    package let price: Int, stock: Int

    package init(top: Option, bottom: Option, price: Int, stock: Int) {
        self.top = top
        self.bottom = bottom
        self.price = price
        self.stock = stock
    }

    package func fits(_ floor: Floor) -> Bool { floor == .top ? stock > 0 : price > 100 }
    /// Who checks: the floor's own option, or a `CASCADED` from above.
    package func checks(_ floor: Floor) -> Bool { floor == .top ? top != .none : bottom != .none || top == .cascaded }
    /// The view the error message names. The bottom one is checked first.
    package var refusedBy: Floor? { [.bottom, .top].first { checks($0) && !fits($0) } }
    package var written: Bool { refusedBy == nil }
    /// The top view still shows the written row.
    package var visible: Bool { written && fits(.top) && fits(.bottom) }
}
