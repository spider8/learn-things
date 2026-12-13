#[derive(Debug, PartialEq, Eq)]
enum ErroLinha {
    SemVirgula,
    NomeVazio,
    NumeroInvalido,
}

fn ler_leitura(linha: &str) -> Result<(&str, i32), ErroLinha> {
    let (name, raw) = linha.split_once(',').ok_or(ErroLinha::SemVirgula)?;
    let name = name.trim();
    if name.is_empty() {
        return Err(ErroLinha::NomeVazio);
    }
    let n = raw.trim().parse::<i32>().map_err(|_| ErroLinha::NumeroInvalido)?;
    Ok((name, n))
}

fn main() {
    println!("{:?}", ler_leitura(" Sol , -12 "));
}
