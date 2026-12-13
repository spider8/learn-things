use std::num::ParseIntError;

// Add up the numbers in a text, one per line. Use ? to return the first error.

fn sum_lines(text: &str) -> Result<i64, ParseIntError> {
    Ok(0)
}

fn main() {
    println!("{:?}", sum_lines("10\n20\n\n-5\n"));
    println!("{:?}", sum_lines("10\ntwenty\n30"));
}
