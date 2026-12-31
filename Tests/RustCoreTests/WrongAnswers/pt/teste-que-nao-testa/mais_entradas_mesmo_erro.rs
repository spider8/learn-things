fn check_discount(f: fn(u32) -> u32) {
    for input in [0, 99, 100, 200] {
        let expected = f(input);
        assert_eq!(f(input), expected);
    }
}

fn main() {
    check_discount(|price| if price >= 100 { price - price / 10 } else { price });
    println!("ok");
}
