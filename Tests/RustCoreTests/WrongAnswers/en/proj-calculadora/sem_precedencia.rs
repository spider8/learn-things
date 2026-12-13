#[derive(Debug, PartialEq, Eq)]
enum CalcError {
    DivisionByZero,
    InvalidSyntax,
}

fn evaluate(expr: &str) -> Result<f64, CalcError> {
    let parts: Vec<&str> = expr.split_whitespace().collect();
    if parts.len() != 3 { return Err(CalcError::InvalidSyntax); }
    let a: f64 = parts[0].parse().map_err(|_| CalcError::InvalidSyntax)?;
    let b: f64 = parts[2].parse().map_err(|_| CalcError::InvalidSyntax)?;
    match parts[1] {
        "+" => Ok(a + b),
        "-" => Ok(a - b),
        "*" => Ok(a * b),
        "/" if b == 0.0 => Err(CalcError::DivisionByZero),
        "/" => Ok(a / b),
        _ => Err(CalcError::InvalidSyntax),
    }
}
