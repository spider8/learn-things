fn verificar_faixa(f: fn(i32, i32, i32) -> i32) {
    let _ = f;
}

fn main() {
    verificar_faixa(|x, lo, hi| x.clamp(lo, hi));
    println!("ok");
}
