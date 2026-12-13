#[derive(Debug, PartialEq, Eq)]
enum ErroLinha {
    SemVirgula,
    NomeVazio,
    NumeroInvalido,
}

fn ler_leitura(linha: &str) -> Result<(&str, i32), ErroLinha> {
    let _ = linha;
    Err(ErroLinha::SemVirgula)
}

fn main() {
    println!("{:?}", ler_leitura(" Sol , -12 "));
}
