trait Rule { fn apply(&self, c: i64) -> i64; }
struct FlatDiscount(i64);
struct PercentDiscount(u8);
impl Rule for FlatDiscount { fn apply(&self, c: i64) -> i64 { c - self.0 } }
impl Rule for PercentDiscount { fn apply(&self, c: i64) -> i64 { c * (100 - i64::from(self.0)) / 100 } }
fn apply_all(v: i64, r: &[Box<dyn Rule>]) -> i64 { r.iter().fold(v, |acc, f| f.apply(acc)) }
