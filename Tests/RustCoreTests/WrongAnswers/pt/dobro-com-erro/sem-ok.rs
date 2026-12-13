use std::num::ParseIntError;

// Muda o tipo de retorno mas esquece o Ok no fim.
fn dobro(texto: &str) -> Result<i32, ParseIntError> {
    let n: i32 = texto.trim().parse()?;
    n * 2
}

fn main() {}
