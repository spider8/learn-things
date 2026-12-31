#[derive(Debug, PartialEq)]
enum PortError {
    Empty,
    NotANumber,
    Reserved(u16),
}

// Esquece os espaços: " 443 " vira NotANumber e "   " não é Empty.
fn parse_port(text: &str) -> Result<u16, PortError> {
    if text.is_empty() {
        return Err(PortError::Empty);
    }
    let port: u16 = text.parse().map_err(|_| PortError::NotANumber)?;
    if port < 1024 {
        return Err(PortError::Reserved(port));
    }
    Ok(port)
}

fn main() {}
