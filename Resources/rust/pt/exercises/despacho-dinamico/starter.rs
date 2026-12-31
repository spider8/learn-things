trait Rule {
    fn apply(&self, cents: i64) -> i64;
}

struct FlatDiscount(i64);
struct PercentDiscount(u8);

impl Rule for FlatDiscount {
    fn apply(&self, cents: i64) -> i64 { let _ = self.0; cents }
}

impl Rule for PercentDiscount {
    fn apply(&self, cents: i64) -> i64 { let _ = self.0; cents }
}

fn apply_all(amount: i64, rules: &[Box<dyn Rule>]) -> i64 {
    let _ = rules;
    amount
}

fn main() {
    let rules: Vec<Box<dyn Rule>> = vec![
        Box::new(PercentDiscount(10)),
        Box::new(FlatDiscount(500)),
    ];
    println!("{}", apply_all(10_000, &rules));
}
