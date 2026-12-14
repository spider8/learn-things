pub fn parse_line(line: &str) -> Result<(&str, i32), &'static str> {
    let (name, raw) = line.split_once(',').ok_or("missing comma")?;
    let name = name.trim();
    if name.is_empty() {
        return Err("empty name");
    }
    let value = raw.trim().parse::<i32>().map_err(|_| "invalid number")?;
    Ok((name, value))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn trims_whitespace() {
        assert_eq!(parse_line(" Sol , 15 "), Ok(("Sol", 15)));
        assert_eq!(parse_line("no_comma"), Err("missing comma"));
    }
}
