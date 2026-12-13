// Drops the ? and uses unwrap: it compiles, but main and the tests expect a Result.
fn double(text: &str) -> i32 {
    let n: i32 = text.trim().parse().unwrap();
    n * 2
}

fn main() {}
