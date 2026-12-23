fn ler_ponteiro(valor: &i32) -> i32 {
    let p: *const i32 = valor;
    unsafe { p.read() }
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
