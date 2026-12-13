// Implemente os dois métodos com match.

#[derive(Debug, PartialEq, Clone, Copy)]
enum Sinal {
    Verde,
    Amarelo,
    Vermelho,
}

impl Sinal {
    fn proximo(self) -> Sinal {
        self
    }

    fn segundos(self) -> u32 {
        0
    }
}

fn main() {
    let mut sinal = Sinal::Verde;
    for _ in 0..4 {
        println!("{sinal:?} por {}s", sinal.segundos());
        sinal = sinal.proximo();
    }
}
