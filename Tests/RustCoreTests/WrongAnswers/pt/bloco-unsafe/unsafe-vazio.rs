fn ler_ponteiro(valor: &i32) -> i32 {
    let _p: *const i32 = valor;
    unsafe {}
    *valor
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
