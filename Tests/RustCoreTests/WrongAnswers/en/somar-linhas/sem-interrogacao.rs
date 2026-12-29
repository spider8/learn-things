// The description asks for `?`.
fn sum_lines(text: &str) -> Result<i64, std::num::ParseIntError> {
    let mut total = 0;
    for line in text.lines().map(str::trim).filter(|l| !l.is_empty()) {
        match line.parse::<i64>() {
            Ok(n) => total += n,
            Err(e) => return Err(e),
        }
    }
    Ok(total)
}

fn main() {}
