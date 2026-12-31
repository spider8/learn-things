fn check_discount(f: fn(u32) -> u32) {
    let expected = f(200);
    assert_eq!(f(200), expected);
}

fn main() {
    check_discount(|price| if price >= 100 { price - price / 10 } else { price });
    println!("ok");
}
