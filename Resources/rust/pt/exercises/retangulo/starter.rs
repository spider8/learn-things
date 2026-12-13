// Implemente os métodos de Retangulo.

#[derive(Debug, PartialEq)]
struct Retangulo {
    largura: u32,
    altura: u32,
}

impl Retangulo {
    fn new(largura: u32, altura: u32) -> Self {
        Self { largura: 0, altura: 0 }
    }

    fn quadrado(lado: u32) -> Self {
        Self::new(0, 0)
    }

    fn area(&self) -> u32 {
        0
    }

    fn perimetro(&self) -> u32 {
        0
    }

    fn cabe_dentro_de(&self, outro: &Retangulo) -> bool {
        false
    }
}

fn main() {
    let foto = Retangulo::new(10, 15);
    let moldura = Retangulo::new(12, 18);
    println!("{foto:?}: área {}, cabe: {}", foto.area(), foto.cabe_dentro_de(&moldura));
}
