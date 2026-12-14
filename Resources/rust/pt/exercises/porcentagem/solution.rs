fn porcentagem(parte: u32, total: u32) -> u32 {
    if total == 0 {
        return 0;
    }
    let parte = u64::from(parte);
    let total = u64::from(total);
    ((parte * 100 + total / 2) / total) as u32
}

fn main() {
    println!("{}%", porcentagem(2, 3));
}
