#[derive(Debug, PartialEq)]
enum PortError {
    Empty,
    NotANumber,
    Reserved(u16),
}

fn parse_port(text: &str) -> Result<u16, PortError> {
    let text = text.trim();
    if text.is_empty() {
        return Err(PortError::Empty);
    }
    let port: u16 = text.parse().map_err(|_| PortError::NotANumber)?;
    if port < 1024 {
        return Err(PortError::Reserved(port));
    }
    Ok(port)
}

fn main() {
    for text in ["8080", " 443 ", "", "http", "22", "70000"] {
        println!("{text:?} -> {:?}", parse_port(text));
    }
}
