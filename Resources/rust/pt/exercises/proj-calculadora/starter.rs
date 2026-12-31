#[derive(Debug, PartialEq, Eq)]
enum CalcError {
    DivisionByZero,
    InvalidSyntax,
}

fn evaluate(expr: &str) -> Result<f64, CalcError> {
    let _ = expr;
    Err(CalcError::InvalidSyntax)
}

fn main() {
    println!("{:?}", evaluate("(2 + 3) * 4"));
}
