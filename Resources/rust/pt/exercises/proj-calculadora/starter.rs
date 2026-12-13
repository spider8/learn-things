#[derive(Debug, PartialEq, Eq)]
enum ErroCalc {
    DivisaoPorZero,
    SintaxeInvalida,
}

fn avaliar(expr: &str) -> Result<f64, ErroCalc> {
    let _ = expr;
    Err(ErroCalc::SintaxeInvalida)
}

fn main() {
    println!("{:?}", avaliar("(2 + 3) * 4"));
}
