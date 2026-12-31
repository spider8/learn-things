fn read_number(text: &str) -> i32 {
    let input = text;
    let input = input.trim();
    let input: i32 = input.parse().unwrap();
    input
}

fn main() {
    println!("{}", read_number("  42 "));
}
