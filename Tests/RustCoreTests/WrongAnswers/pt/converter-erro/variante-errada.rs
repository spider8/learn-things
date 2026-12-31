use std::num::ParseIntError;

#[derive(Debug)]
enum AgeError {
    NotANumber(ParseIntError),
    Impossible(i32),
}

// Converte todo erro de parse em Impossible(0).
impl From<ParseIntError> for AgeError {
    fn from(_error: ParseIntError) -> Self {
        AgeError::Impossible(0)
    }
}

fn parse_age(text: &str) -> Result<i32, AgeError> {
    let age = text.trim().parse::<i32>()?;
    if !(0..=150).contains(&age) {
        return Err(AgeError::Impossible(age));
    }
    Ok(age)
}

fn main() {
    let _ = AgeError::NotANumber("x".parse::<i32>().unwrap_err());
}
