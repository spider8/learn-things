fn backup() -> i32 {
    print!("B ");
    5
}

fn main() {
    let n = Some(8);
    println!("{}", n.unwrap_or(backup()));
}
