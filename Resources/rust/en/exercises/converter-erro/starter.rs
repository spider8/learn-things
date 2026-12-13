use std::num::ParseIntError;

// Make it compile without changing parse_age: teach ? to convert the error.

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
    for text in ["31", "thirty", "200"] {
        match parse_age(text) {
            Ok(n) => println!("{n} years old"),
            Err(AgeError::NotANumber(e)) => println!("{text:?}: {e}"),
            Err(AgeError::Impossible(n)) => println!("{n} is not an age"),
        }
    }
}
