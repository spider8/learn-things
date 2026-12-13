use std::num::ParseIntError;

fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    let mut total = 0;
    for line in text.lines() {
        let line = line.trim();
        if line.is_empty() {
            continue;
        }
        let n: i64 = line.parse()?;
        total += n;
    }
    Ok(total)
}

fn main() {
    println!("{:?}", sum_lines("10\n20\n\n-5\n"));
    println!("{:?}", sum_lines("10\ntwenty\n30"));
}
