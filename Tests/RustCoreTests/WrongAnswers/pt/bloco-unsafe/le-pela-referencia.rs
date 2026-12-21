fn ler_ponteiro(valor: &i32) -> i32 {
    *valor
}

fn main() {
    let n = 42;
    println!("{}", ler_ponteiro(&n));
}
