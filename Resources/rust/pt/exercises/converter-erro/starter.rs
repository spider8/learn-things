use std::num::ParseIntError;

// Faça compilar sem mudar parse_age: ensine o ? a converter o erro.

#[derive(Debug)]
enum AgeError {
    NotANumber(ParseIntError),
    Impossible(i32),
}

fn parse_age(text: &str) -> Result<i32, AgeError> {
    let age = text.trim().parse::<i32>()?;
    if !(0..=150).contains(&age) {
        return Err(AgeError::Impossible(age));
    }
    Ok(age)
}

fn main() {
    for text in ["31", "trinta", "200"] {
        match parse_age(text) {
            Ok(n) => println!("{n} anos"),
            Err(AgeError::NotANumber(e)) => println!("{text:?}: {e}"),
            Err(AgeError::Impossible(n)) => println!("{n} não é uma idade"),
        }
    }
}
