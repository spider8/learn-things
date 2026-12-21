#[derive(Debug, PartialEq, Eq)]
enum ErroLinha {
    SemVirgula,
    NomeVazio,
    NumeroInvalido,
}

fn ler_leitura(linha: &str) -> Result<(&str, i32), ErroLinha> {
    let (nome, resto) = linha.split_once(',').ok_or(ErroLinha::SemVirgula)?;
    let nome = nome.trim();
    if nome.is_empty() {
        return Err(ErroLinha::NomeVazio);
    }
    let n = resto.trim().parse::<i32>().map_err(|_| ErroLinha::NumeroInvalido)?;
    Ok((nome, n))
}

fn main() {
    println!("{:?}", ler_leitura(" Sol , -12 "));
}
