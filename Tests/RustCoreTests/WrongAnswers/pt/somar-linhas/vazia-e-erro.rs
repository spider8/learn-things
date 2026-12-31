use std::num::ParseIntError;

// Não pula as linhas vazias: o parse de "" falha.
fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for line in text.lines() {
        let n: i64 = line.trim().parse()?;
        total += n;
    }
    Ok(total)
}

fn main() {}
