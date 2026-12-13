struct Pedido {
    cliente: String,
    itens: u32,
    pago: bool,
}

fn main() {
    let primeiro = Pedido { cliente: String::from("Rui"), itens: 2, pago: false };
    let segundo = Pedido { pago: true, ..primeiro };
    println!("{} {}", segundo.cliente, segundo.pago);
    println!("{} {}", primeiro.itens, primeiro.pago);
}
