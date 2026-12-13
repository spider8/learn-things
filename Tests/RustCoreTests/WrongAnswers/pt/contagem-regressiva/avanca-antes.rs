struct Regressiva {
    atual: u32,
    passo: u32,
}

impl Regressiva {
    fn new(inicio: u32, passo: u32) -> Regressiva {
        Regressiva { atual: inicio, passo }
    }
}

// Avança antes de devolver: pula o primeiro número.
impl Iterator for Regressiva {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        self.atual = self.atual.saturating_sub(self.passo);
        if self.atual == 0 { None } else { Some(self.atual) }
    }
}

fn main() {}
