fn soma_dos_quadrados(valores: &[i32]) -> i32 {
    valores.iter().map(|v| v * v).sum()
}

fn palavras_compridas(texto: &str, minimo: usize) -> Vec<&str> {
    texto.split_whitespace().filter(|p| p.chars().count() >= minimo).collect()
}

// any no lugar de all.
fn todos_positivos(valores: &[i32]) -> bool {
    valores.iter().any(|v| *v > 0)
}

fn main() {}
