fn pedido(s: &str) -> Result<(&str, u16), &'static str> {
    let (nome, resto) = s.split_once(':').ok_or("formato")?;
    let nome = nome.trim();
    if nome.is_empty() { return Err("formato"); }
    let n = resto.trim().parse::<u16>().map_err(|_| "quantidade")?;
    if n == 0 { return Err("quantidade"); }
    Ok((nome, n))
}

fn main() {
    println!("{:?}", pedido("kiwi:3"));
}
