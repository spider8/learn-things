fn verificar_retirada(f: fn(&mut Vec<i32>) -> Option<i32>) {
    let _ = f;
}

fn main() {
    verificar_retirada(|v| v.pop());
    println!("ok");
}
