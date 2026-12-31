#[derive(Debug, PartialEq, Eq)]
enum LineError {
    MissingComma,
    EmptyName,
    InvalidNumber,
}

fn parse_reading(line: &str) -> Result<(&str, i32), LineError> {
    let (name, raw) = line.split_once(',').ok_or(LineError::MissingComma)?;
    let name = name.trim();
    if name.is_empty() {
        return Err(LineError::EmptyName);
    }
    let n = raw.trim().parse::<i32>().map_err(|_| LineError::InvalidNumber)?;
    Ok((name, n))
}

fn main() {
    println!("{:?}", parse_reading(" Sol , -12 "));
}
