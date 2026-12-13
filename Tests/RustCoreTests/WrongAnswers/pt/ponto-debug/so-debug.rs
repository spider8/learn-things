// Só o Debug: o == continua sem compilar.
#[derive(Debug)]
struct Ponto {
    x: i32,
    y: i32,
}

fn meio(a: &Ponto, b: &Ponto) -> Ponto {
    Ponto { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }
}

fn main() {}
