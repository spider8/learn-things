pub fn parse_line(line: &str) -> Result<(&str, i32), &'static str> {
    let (name, raw) = line.split_once(',').ok_or("sem vírgula")?;
    let name = name.trim();
    if name.is_empty() {
        return Err("nome vazio");
    }
    let value = raw.trim().parse::<i32>().map_err(|_| "número inválido")?;
    Ok((name, value))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn trims_whitespace() {
        assert_eq!(parse_line(" Sol , 15 "), Ok(("Sol", 15)));
        assert_eq!(parse_line("sem_virgula"), Err("sem vírgula"));
    }
}
