use std::num::ParseIntError;

// Changes the return type but forgets the Ok at the end.
fn double(text: &str) -> Result<i32, ParseIntError> {
    let n: i32 = text.trim().parse()?;
    n * 2
}

fn main() {}
