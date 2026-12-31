// Esquece de recusar a quantidade zero.
fn order(s: &str) -> Result<(&str, u16), &'static str> {
    let (name, raw) = s.split_once(':').ok_or("formato")?;
    let name = name.trim();
    if name.is_empty() { return Err("formato"); }
    let n = raw.trim().parse::<u16>().map_err(|_| "quantidade")?;
    Ok((name, n))
}

fn main() {}
