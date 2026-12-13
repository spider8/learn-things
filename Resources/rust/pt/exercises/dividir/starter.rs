// Implemente as funções com Option, sem unwrap.

fn dividir(a: i32, b: i32) -> Option<i32> {
    None
}

fn somar(a: Option<i32>, b: Option<i32>) -> Option<i32> {
    None
}

fn ou_zero(valor: Option<i32>) -> i32 {
    -1
}

fn main() {
    println!("{:?} {:?}", dividir(10, 3), dividir(1, 0));
    println!("{:?}", somar(dividir(10, 2), dividir(9, 3)));
    println!("{}", ou_zero(dividir(1, 0)));
}
