use std::num::ParseIntError;

// Does not skip the empty lines: parsing "" fails.
fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for line in text.lines() {
        let n: i64 = line.trim().parse()?;
        total += n;
    }
    Ok(total)
}

fn main() {}
