fn order(s: &str) -> Result<(&str, u16), &'static str> {
    let (name, raw) = s.split_once(':').ok_or("format")?;
    let name = name.trim();
    if name.is_empty() { return Err("format"); }
    let n = raw.trim().parse::<u16>().map_err(|_| "quantity")?;
    if n == 0 { return Err("quantity"); }
    Ok((name, n))
}

fn main() {
    println!("{:?}", order("kiwi:3"));
}
