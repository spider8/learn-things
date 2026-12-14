trait Rule {
    fn apply(&self, cents: i64) -> i64;
}

struct FlatDiscount(i64);
struct PercentDiscount(u8);

impl Rule for FlatDiscount {
    fn apply(&self, cents: i64) -> i64 {
        (cents - self.0.max(0)).max(0)
    }
}

impl Rule for PercentDiscount {
    fn apply(&self, cents: i64) -> i64 {
        let p = i64::from(self.0.min(100));
        (cents * (100 - p) / 100).max(0)
    }
}

fn apply_all(amount: i64, rules: &[Box<dyn Rule>]) -> i64 {
    rules.iter().fold(amount, |acc, r| r.apply(acc))
}

fn main() {
    let rules: Vec<Box<dyn Rule>> = vec![
        Box::new(PercentDiscount(10)),
        Box::new(FlatDiscount(500)),
    ];
    println!("{}", apply_all(10_000, &rules));
}
