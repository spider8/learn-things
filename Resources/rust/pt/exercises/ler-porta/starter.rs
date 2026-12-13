// Implemente ler_porta devolvendo o erro certo para cada caso.

#[derive(Debug, PartialEq)]
enum ErroDePorta {
    Vazia,
    NaoNumero,
    Reservada(u16),
}

fn ler_porta(texto: &str) -> Result<u16, ErroDePorta> {
    Err(ErroDePorta::Vazia)
}

fn main() {
    for texto in ["8080", " 443 ", "", "http", "22", "70000"] {
        println!("{texto:?} -> {:?}", ler_porta(texto));
    }
}
