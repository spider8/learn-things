struct Regressiva {
    atual: u32,
    passo: u32,
}

impl Regressiva {
    fn new(inicio: u32, passo: u32) -> Regressiva {
        Regressiva { atual: inicio, passo }
    }
}

// Subtrai sem saturar: com passo 3 a partir de 10, 1 - 3 estoura o u32.
impl Iterator for Regressiva {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        if self.atual == 0 {
            return None;
        }
        let valor = self.atual;
        self.atual -= self.passo;
        Some(valor)
    }
}

fn main() {}
