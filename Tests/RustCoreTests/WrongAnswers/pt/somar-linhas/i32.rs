use std::num::ParseIntError;

fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for line in text.lines() {
        let line = line.trim();
        if line.is_empty() {
            continue;
        }
        let n: i32 = line.parse()?;
        total += n as i64;
    }
    Ok(total)
}

fn main() {}
