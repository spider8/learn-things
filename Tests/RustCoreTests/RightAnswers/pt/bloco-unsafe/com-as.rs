fn ler_ponteiro(valor: &i32) -> i32 {
    let p = valor as *const i32;
    let n = unsafe { *p };
    n
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
