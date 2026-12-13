trait Regra {
    fn aplicar(&self, centavos: i64) -> i64;
}

struct DescontoFixo(i64);
struct DescontoPercentual(u8);

impl Regra for DescontoFixo {
    fn aplicar(&self, centavos: i64) -> i64 { let _ = self.0; centavos }
}

impl Regra for DescontoPercentual {
    fn aplicar(&self, centavos: i64) -> i64 { let _ = self.0; centavos }
}

fn aplicar_todas(valor: i64, regras: &[Box<dyn Regra>]) -> i64 {
    let _ = regras;
    valor
}

fn main() {
    let regras: Vec<Box<dyn Regra>> = vec![
        Box::new(DescontoPercentual(10)),
        Box::new(DescontoFixo(500)),
    ];
    println!("{}", aplicar_todas(10_000, &regras));
}
