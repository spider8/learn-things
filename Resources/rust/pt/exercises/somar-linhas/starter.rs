use std::num::ParseIntError;

// Some os números de um texto, um por linha. Use ? para devolver o primeiro erro.

fn somar_linhas(texto: &str) -> Result<i64, ParseIntError> {
    Ok(0)
}

fn main() {
    println!("{:?}", somar_linhas("10\n20\n\n-5\n"));
    println!("{:?}", somar_linhas("10\nvinte\n30"));
}
