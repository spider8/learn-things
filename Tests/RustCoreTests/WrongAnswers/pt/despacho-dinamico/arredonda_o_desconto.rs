trait Regra {
    fn aplicar(&self, centavos: i64) -> i64;
}

struct DescontoFixo(i64);
struct DescontoPercentual(u8);

impl Regra for DescontoFixo {
    fn aplicar(&self, centavos: i64) -> i64 {
        (centavos - self.0.max(0)).max(0)
    }
}

impl Regra for DescontoPercentual {
    fn aplicar(&self, centavos: i64) -> i64 {
        let p = i64::from(self.0.min(100));
        (centavos - centavos * p / 100).max(0)
    }
}

fn aplicar_todas(valor: i64, regras: &[Box<dyn Regra>]) -> i64 {
    regras.iter().fold(valor, |acc, r| r.aplicar(acc))
}

fn main() {
    let regras: Vec<Box<dyn Regra>> = vec![
        Box::new(DescontoPercentual(10)),
        Box::new(DescontoFixo(500)),
    ];
    println!("{}", aplicar_todas(10_000, &regras));
}
