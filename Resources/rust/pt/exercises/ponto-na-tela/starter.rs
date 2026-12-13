use std::fmt;

// Faça compilar: o main quer mostrar Ponto e Segmento com {}.

struct Ponto {
    x: i32,
    y: i32,
}

struct Segmento {
    inicio: Ponto,
    fim: Ponto,
}

fn main() {
    let s = Segmento { inicio: Ponto { x: 0, y: 0 }, fim: Ponto { x: 3, y: -4 } };
    println!("{}", s.inicio);
    println!("{s}");
}
