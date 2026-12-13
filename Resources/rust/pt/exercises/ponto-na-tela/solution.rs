use std::fmt;

struct Ponto {
    x: i32,
    y: i32,
}

struct Segmento {
    inicio: Ponto,
    fim: Ponto,
}

impl fmt::Display for Ponto {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "({}, {})", self.x, self.y)
    }
}

impl fmt::Display for Segmento {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} até {}", self.inicio, self.fim)
    }
}

fn main() {
    let s = Segmento { inicio: Ponto { x: 0, y: 0 }, fim: Ponto { x: 3, y: -4 } };
    println!("{}", s.inicio);
    println!("{s}");
}
