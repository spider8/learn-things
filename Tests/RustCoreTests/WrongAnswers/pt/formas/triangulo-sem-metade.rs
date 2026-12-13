use std::f64::consts::PI;

enum Forma {
    Circulo { raio: f64 },
    Retangulo { largura: f64, altura: f64 },
    Triangulo { base: f64, altura: f64 },
}

impl Forma {
    fn area(&self) -> f64 {
        match self {
            Forma::Circulo { raio } => 2.0 * PI * raio,
            Forma::Retangulo { largura, altura } => largura * altura,
            Forma::Triangulo { base, altura } => base * altura,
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

fn main() {}
