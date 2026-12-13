// Faça compilar: o ponto precisa poder ser impresso com {:?} e comparado com ==.

struct Ponto {
    x: i32,
    y: i32,
}

fn meio(a: &Ponto, b: &Ponto) -> Ponto {
    Ponto { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }
}

fn main() {
    let a = Ponto { x: 0, y: 0 };
    let b = Ponto { x: 10, y: 4 };
    let m = meio(&a, &b);
    println!("{m:?}");
    println!("{}", m == Ponto { x: 5, y: 2 });
}
