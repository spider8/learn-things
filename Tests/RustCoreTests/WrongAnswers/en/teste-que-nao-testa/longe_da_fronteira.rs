fn check_discount(f: fn(u32) -> u32) {
    assert_eq!(f(200), 180);
    assert_eq!(f(50), 50);
}

fn main() {
    check_discount(|price| if price >= 100 { price - price / 10 } else { price });
    println!("ok");
}
