use std::num::ParseIntError;

fn somar(textos: &[&str]) -> Result<i32, ParseIntError> {
    let mut total = 0;
    for t in textos {
        let n: i32 = t.parse()?;
        println!("somou {n}");
        total += n;
    }
    Ok(total)
}

fn main() {
    println!("{:?}", somar(&["1", "dois", "3"]));
}
