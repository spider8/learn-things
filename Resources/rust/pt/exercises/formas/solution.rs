use std::f64::consts::PI;

enum Forma {
    Circulo { raio: f64 },
    Retangulo { largura: f64, altura: f64 },
    Triangulo { base: f64, altura: f64 },
}

impl Forma {
    fn area(&self) -> f64 {
        match self {
            Forma::Circulo { raio } => PI * raio * raio,
            Forma::Retangulo { largura, altura } => largura * altura,
            Forma::Triangulo { base, altura } => base * altura / 2.0,
        }
    }

    fn nome(&self) -> &str {
        match self {
            Forma::Circulo { .. } => "círculo",
            Forma::Retangulo { .. } => "retângulo",
            Forma::Triangulo { .. } => "triângulo",
        }
    }
}

fn main() {
    let formas = [
        Forma::Circulo { raio: 1.0 },
        Forma::Retangulo { largura: 3.0, altura: 2.0 },
        Forma::Triangulo { base: 4.0, altura: 5.0 },
    ];
    for f in &formas {
        println!("{}: {:.2}", f.nome(), f.area());
    }
}
