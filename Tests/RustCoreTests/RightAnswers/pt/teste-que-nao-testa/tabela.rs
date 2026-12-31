fn check_discount(f: fn(u32) -> u32) {
    for (input, expected) in [(0, 0), (99, 99), (100, 90), (1000, 900)] {
        assert_eq!(f(input), expected, "entrada = {input}");
    }
}

fn main() {
    check_discount(|price| {
        if price >= 100 {
            price - price / 10
        } else {
            price
        }
    });
    println!("ok");
}
