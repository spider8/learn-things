fn percentage(part: u32, total: u32) -> u32 {
    if total == 0 {
        return 0;
    }
    let part = u64::from(part);
    let total = u64::from(total);
    ((part * 100 + total / 2) / total) as u32
}

fn main() {
    println!("{}%", percentage(2, 3));
}
