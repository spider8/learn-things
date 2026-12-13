use std::num::ParseIntError;

#[derive(Debug)]
enum ErroDeIdade {
    NaoNumero(ParseIntError),
    Impossivel(i32),
}

impl From<ParseIntError> for ErroDeIdade {
    fn from(erro: ParseIntError) -> Self {
        ErroDeIdade::NaoNumero(erro)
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
    for texto in ["31", "trinta", "200"] {
        match ler_idade(texto) {
            Ok(n) => println!("{n} anos"),
            Err(ErroDeIdade::NaoNumero(e)) => println!("{texto:?}: {e}"),
            Err(ErroDeIdade::Impossivel(n)) => println!("{n} não é uma idade"),
        }
    }
}
