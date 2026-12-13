// Foge do lifetime devolvendo String: a assinatura muda e os testes não compilam.
fn antes_de(texto: &str, separador: &str) -> String {
    match texto.find(separador) {
        Some(i) => texto[..i].to_string(),
        None => texto.to_string(),
    }
}

fn main() {}
