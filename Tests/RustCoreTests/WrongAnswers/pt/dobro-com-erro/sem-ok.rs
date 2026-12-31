use std::num::ParseIntError;

// Muda o tipo de retorno mas esquece o Ok no fim.
fn double(text: &str) -> Result<i32, ParseIntError> {
    let n: i32 = text.trim().parse()?;
    n * 2
}

fn main() {}
