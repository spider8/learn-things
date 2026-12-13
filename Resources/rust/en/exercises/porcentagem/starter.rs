// Implement: a rounded percentage, and 0 when the total is zero.

fn percentage(part: u32, total: u32) -> u32 {
    part * 100 / total
}

fn main() {
    println!("{}%", percentage(2, 3));
}
