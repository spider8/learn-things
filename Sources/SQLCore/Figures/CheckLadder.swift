/// Duas views atualizáveis empilhadas, `estoque > 0` sobre `preco > 100`, e um `UPDATE` feito pela de cima.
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
    /// Quem confere: a opção do próprio andar, ou um `CASCADED` de cima.
    package func checks(_ floor: Floor) -> Bool { floor == .top ? top != .none : bottom != .none || top == .cascaded }
    /// A view que a mensagem de erro cita. A de baixo é conferida primeiro.
    package var refusedBy: Floor? { [.bottom, .top].first { checks($0) && !fits($0) } }
    package var written: Bool { refusedBy == nil }
    /// A view de cima ainda mostra a linha gravada.
    package var visible: Bool { written && fits(.top) && fits(.bottom) }
}
