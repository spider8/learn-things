#[derive(Debug, PartialEq, Eq)]
enum ErroCalc {
    DivisaoPorZero,
    SintaxeInvalida,
}

fn avaliar(expr: &str) -> Result<f64, ErroCalc> {
    let parts: Vec<&str> = expr.split_whitespace().collect();
    if parts.len() != 3 { return Err(ErroCalc::SintaxeInvalida); }
    let a: f64 = parts[0].parse().map_err(|_| ErroCalc::SintaxeInvalida)?;
    let b: f64 = parts[2].parse().map_err(|_| ErroCalc::SintaxeInvalida)?;
    match parts[1] {
        "+" => Ok(a + b),
        "-" => Ok(a - b),
        "*" => Ok(a * b),
        "/" if b == 0.0 => Err(ErroCalc::DivisaoPorZero),
        "/" => Ok(a / b),
        _ => Err(ErroCalc::SintaxeInvalida),
    }
}
