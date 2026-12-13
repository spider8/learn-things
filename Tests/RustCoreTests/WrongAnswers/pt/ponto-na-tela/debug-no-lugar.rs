use std::fmt;

#[derive(Debug)]
struct Ponto {
    x: i32,
    y: i32,
}

struct Segmento {
    inicio: Ponto,
    fim: Ponto,
}

// Usa o Debug do ponto dentro do Display.
impl fmt::Display for Ponto {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{:?}", self)
    }
}

impl fmt::Display for Segmento {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} até {}", self.inicio, self.fim)
    }
}

fn main() {}
