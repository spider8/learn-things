// Make it compile with shadowing: a new let for each stage, no mut.

fn read_number(text: &str) -> i32 {
    let mut input = text;
    input = input.trim();
    input = input.parse::<i32>().unwrap();
    input
}

fn main() {
    println!("{}", read_number("  42 "));
}
