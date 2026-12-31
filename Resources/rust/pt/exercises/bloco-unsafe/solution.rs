fn read_ref(value: &i32) -> i32 {
    let p: *const i32 = value;
    // SAFETY: `p` vem de uma referência `&i32` válida, alinhada e viva durante toda a leitura.
    unsafe { *p }
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
