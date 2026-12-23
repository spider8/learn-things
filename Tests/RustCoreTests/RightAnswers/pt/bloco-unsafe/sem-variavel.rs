fn ler_ponteiro(valor: &i32) -> i32 {
    unsafe { *(valor as *const i32) }
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
