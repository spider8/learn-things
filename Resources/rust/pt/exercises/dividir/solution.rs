fn dividir(a: i32, b: i32) -> Option<i32> {
    if b == 0 { None } else { Some(a / b) }
}

fn somar(a: Option<i32>, b: Option<i32>) -> Option<i32> {
    match (a, b) {
        (Some(x), Some(y)) => Some(x + y),
        _ => None,
    }
}

fn ou_zero(valor: Option<i32>) -> i32 {
    valor.unwrap_or(0)
}

fn main() {
    println!("{:?} {:?}", dividir(10, 3), dividir(1, 0));
    println!("{:?}", somar(dividir(10, 2), dividir(9, 3)));
    println!("{}", ou_zero(dividir(1, 0)));
}
