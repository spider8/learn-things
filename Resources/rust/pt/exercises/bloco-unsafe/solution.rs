fn ler_ponteiro(valor: &i32) -> i32 {
    let p: *const i32 = valor;
    // SAFETY: `p` vem de uma referência `&i32` válida, alinhada e viva durante toda a leitura.
    unsafe { *p }
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
