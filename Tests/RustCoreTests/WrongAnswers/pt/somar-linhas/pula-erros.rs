use std::num::ParseIntError;

// Ignora o que não é número em vez de devolver o erro.
fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for line in text.lines() {
        if let Ok(n) = line.trim().parse::<i64>() {
            total += n;
        }
    }
    Ok(total)
}

fn main() {}
