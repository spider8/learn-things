fn ler_numero(texto: &str) -> i32 {
    let entrada = texto;
    let entrada = entrada.trim();
    let entrada: i32 = entrada.parse().unwrap();
    entrada
}

fn main() {
    println!("{}", ler_numero("  42 "));
}
