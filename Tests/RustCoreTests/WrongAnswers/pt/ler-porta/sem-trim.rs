#[derive(Debug, PartialEq)]
enum ErroDePorta {
    Vazia,
    NaoNumero,
    Reservada(u16),
}

// Esquece os espaços: " 443 " vira NaoNumero e "   " não é Vazia.
fn ler_porta(texto: &str) -> Result<u16, ErroDePorta> {
    if texto.is_empty() {
        return Err(ErroDePorta::Vazia);
    }
    let porta: u16 = texto.parse().map_err(|_| ErroDePorta::NaoNumero)?;
    if porta < 1024 {
        return Err(ErroDePorta::Reservada(porta));
    }
    Ok(porta)
}

fn main() {}
