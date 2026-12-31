use std::num::ParseIntError;

fn add_all(texts: &[&str]) -> Result<i32, ParseIntError> {
    let mut total = 0;
    for t in texts {
        let n: i32 = t.parse()?;
        println!("somou {n}");
        total += n;
    }
    Ok(total)
}

fn main() {
    println!("{:?}", add_all(&["1", "dois", "3"]));
}
