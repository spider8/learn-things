// Marca a função em vez do bloco: agora quem chama é que não compila.
unsafe fn read_ref(value: &i32) -> i32 {
    let p: *const i32 = value;
    *p
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
