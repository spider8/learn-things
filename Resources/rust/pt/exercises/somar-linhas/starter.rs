use std::num::ParseIntError;

// Some os números de um texto, um por linha. Use ? para devolver o primeiro erro.

fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    Ok(0)
}

fn main() {
    println!("{:?}", sum_lines("10\n20\n\n-5\n"));
    println!("{:?}", sum_lines("10\nvinte\n30"));
}
