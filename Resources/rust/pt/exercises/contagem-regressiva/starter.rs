// Implemente next para que Regressiva conte de inicio até 1, de passo em passo.

struct Regressiva {
    atual: u32,
    passo: u32,
}

impl Regressiva {
    fn new(inicio: u32, passo: u32) -> Regressiva {
        Regressiva { atual: inicio, passo }
    }
}

impl Iterator for Regressiva {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        None
    }
}

fn main() {
    let numeros: Vec<u32> = Regressiva::new(10, 3).collect();
    println!("{numeros:?}");
}
