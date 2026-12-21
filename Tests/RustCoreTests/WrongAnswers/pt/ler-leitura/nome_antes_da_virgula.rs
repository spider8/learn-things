#[derive(Debug, PartialEq, Eq)]
enum ErroLinha {
    SemVirgula,
    NomeVazio,
    NumeroInvalido,
}

fn ler_leitura(linha: &str) -> Result<(&str, i32), ErroLinha> {
    let nome = linha.split(',').next().unwrap().trim();
    if nome.is_empty() {
        return Err(ErroLinha::NomeVazio);
    }
    let (_, resto) = linha.split_once(',').ok_or(ErroLinha::SemVirgula)?;
    let n = resto.trim().parse::<i32>().map_err(|_| ErroLinha::NumeroInvalido)?;
    Ok((nome, n))
}

fn main() {
    println!("{:?}", ler_leitura(" Sol , -12 "));
}
