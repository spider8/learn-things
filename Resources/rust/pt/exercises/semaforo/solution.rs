#[derive(Debug, PartialEq, Clone, Copy)]
enum Sinal {
    Verde,
    Amarelo,
    Vermelho,
}

impl Sinal {
    fn proximo(self) -> Sinal {
        match self {
            Sinal::Verde => Sinal::Amarelo,
            Sinal::Amarelo => Sinal::Vermelho,
            Sinal::Vermelho => Sinal::Verde,
        }
    }

    fn segundos(self) -> u32 {
        match self {
            Sinal::Verde => 40,
            Sinal::Amarelo => 5,
            Sinal::Vermelho => 45,
        }
    }
}

fn main() {
    let mut sinal = Sinal::Verde;
    for _ in 0..4 {
        println!("{sinal:?} por {}s", sinal.segundos());
        sinal = sinal.proximo();
    }
}
