fn verificar_capacidade(f: fn(usize, usize) -> bool) {
    let _ = f;
}

fn main() {
    verificar_capacidade(|used, cap| used < cap);
    println!("ok");
}
