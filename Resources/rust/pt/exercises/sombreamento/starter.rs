// Faça compilar com sombreamento: um let novo para cada etapa, sem mut.

fn ler_numero(texto: &str) -> i32 {
    let entrada = texto;
    entrada = entrada.trim();
    entrada = entrada.parse::<i32>().unwrap();
    entrada
}

fn main() {
    println!("{}", ler_numero("  42 "));
}
