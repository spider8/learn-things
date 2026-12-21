// Marca a função em vez do bloco: agora quem chama é que não compila.
unsafe fn ler_ponteiro(valor: &i32) -> i32 {
    let p: *const i32 = valor;
    *p
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
