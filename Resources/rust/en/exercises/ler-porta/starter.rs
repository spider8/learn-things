// Implement parse_port, returning the right error for each case.

#[derive(Debug, PartialEq)]
enum PortError {
    Empty,
    NotANumber,
    Reserved(u16),
}

fn parse_port(text: &str) -> Result<u16, PortError> {
    Err(PortError::Empty)
}

fn main() {
    for text in ["8080", " 443 ", "", "http", "22", "70000"] {
        println!("{text:?} -> {:?}", parse_port(text));
    }
}
