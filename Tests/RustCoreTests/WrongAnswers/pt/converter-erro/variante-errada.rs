use std::num::ParseIntError;

#[derive(Debug)]
enum ErroDeIdade {
    NaoNumero(ParseIntError),
    Impossivel(i32),
}

// Converte todo erro de parse em Impossivel(0).
impl From<ParseIntError> for ErroDeIdade {
    fn from(_erro: ParseIntError) -> Self {
        ErroDeIdade::Impossivel(0)
    }
}

fn ler_idade(texto: &str) -> Result<i32, ErroDeIdade> {
    let idade = texto.trim().parse::<i32>()?;
    if !(0..=150).contains(&idade) {
        return Err(ErroDeIdade::Impossivel(idade));
    }
    Ok(idade)
}

fn main() {
    let _ = ErroDeIdade::NaoNumero("x".parse::<i32>().unwrap_err());
}
