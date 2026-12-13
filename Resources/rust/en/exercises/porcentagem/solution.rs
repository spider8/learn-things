fn percentage(part: u32, total: u32) -> u32 {
    if total == 0 {
        return 0;
    }
    (part as f64 / total as f64 * 100.0).round() as u32
}

fn main() {
    println!("{}%", percentage(2, 3));
}
