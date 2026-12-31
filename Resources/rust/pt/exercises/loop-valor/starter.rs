fn main() {
    let mut points = 0;
    let total = loop {
        points += 3;
        if points > 10 {
            break points * 2;
        }
    };
    println!("{total}");
}
