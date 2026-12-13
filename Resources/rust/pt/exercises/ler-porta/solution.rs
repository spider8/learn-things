#[derive(Debug, PartialEq)]
enum ErroDePorta {
    Vazia,
    NaoNumero,
    Reservada(u16),
}

fn ler_porta(texto: &str) -> Result<u16, ErroDePorta> {
    let texto = texto.trim();
    if texto.is_empty() {
        return Err(ErroDePorta::Vazia);
    }
    let porta: u16 = texto.parse().map_err(|_| ErroDePorta::NaoNumero)?;
    if porta < 1024 {
        return Err(ErroDePorta::Reservada(porta));
    }
    Ok(porta)
}

fn main() {
    for texto in ["8080", " 443 ", "", "http", "22", "70000"] {
        println!("{texto:?} -> {:?}", ler_porta(texto));
    }
}
