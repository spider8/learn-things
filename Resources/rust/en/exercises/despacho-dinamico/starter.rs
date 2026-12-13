trait Rule {
    fn apply(&self, centavos: i64) -> i64;
}

struct FlatDiscount(i64);
struct PercentDiscount(u8);

impl Rule for FlatDiscount {
    fn apply(&self, centavos: i64) -> i64 { let _ = self.0; centavos }
}

impl Rule for PercentDiscount {
    fn apply(&self, centavos: i64) -> i64 { let _ = self.0; centavos }
}

fn apply_all(valor: i64, regras: &[Box<dyn Rule>]) -> i64 {
    let _ = regras;
    valor
}

fn main() {
    let regras: Vec<Box<dyn Rule>> = vec![
        Box::new(PercentDiscount(10)),
        Box::new(FlatDiscount(500)),
    ];
    println!("{}", apply_all(10_000, &regras));
}
