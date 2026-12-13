#[derive(Debug, PartialEq)]
struct Retangulo {
    largura: u32,
    altura: u32,
}

impl Retangulo {
    fn new(largura: u32, altura: u32) -> Self {
        Self { largura, altura }
    }

    fn quadrado(lado: u32) -> Self {
        Self::new(lado, lado)
    }

    fn area(&self) -> u32 {
        self.largura * self.altura
    }

    fn perimetro(&self) -> u32 {
        2 * (self.largura + self.altura)
    }

    fn cabe_dentro_de(&self, outro: &Retangulo) -> bool {
        let direto = self.largura <= outro.largura && self.altura <= outro.altura;
        let deitado = self.altura <= outro.largura && self.largura <= outro.altura;
        direto || deitado
    }
}

fn main() {
    let foto = Retangulo::new(10, 15);
    let moldura = Retangulo::new(12, 18);
    println!("{foto:?}: área {}, cabe: {}", foto.area(), foto.cabe_dentro_de(&moldura));
}
