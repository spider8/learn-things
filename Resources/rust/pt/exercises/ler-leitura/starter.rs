#[derive(Debug, PartialEq, Eq)]
enum LineError {
    MissingComma,
    EmptyName,
    InvalidNumber,
}

fn parse_reading(line: &str) -> Result<(&str, i32), LineError> {
    let _ = line;
    Err(LineError::MissingComma)
}

fn main() {
    println!("{:?}", parse_reading(" Sol , -12 "));
}
