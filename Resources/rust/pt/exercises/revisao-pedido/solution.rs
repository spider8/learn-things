fn pedido(s: &str) -> Result<(&str, u16), &'static str> {
    let (name, raw) = s.split_once(':').ok_or("formato")?;
    let name = name.trim();
    if name.is_empty() { return Err("formato"); }
    let n = raw.trim().parse::<u16>().map_err(|_| "quantidade")?;
    if n == 0 { return Err("quantidade"); }
    Ok((name, n))
}

fn main() {
    println!("{:?}", pedido("kiwi:3"));
}
