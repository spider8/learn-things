trait Regra { fn aplicar(&self, c: i64) -> i64; }
struct DescontoFixo(i64);
struct DescontoPercentual(u8);
impl Regra for DescontoFixo { fn aplicar(&self, c: i64) -> i64 { c - self.0 } }
impl Regra for DescontoPercentual { fn aplicar(&self, c: i64) -> i64 { c * (100 - i64::from(self.0)) / 100 } }
fn aplicar_todas(v: i64, r: &[Box<dyn Regra>]) -> i64 { r.iter().fold(v, |acc, f| f.aplicar(acc)) }
