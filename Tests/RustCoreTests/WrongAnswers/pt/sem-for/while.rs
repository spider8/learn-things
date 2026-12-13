// Troca for por while: sem a palavra, mas ainda um laço com variáveis de apoio.
fn soma_dos_quadrados(valores: &[i32]) -> i32 {
    let mut total = 0;
    let mut i = 0;
    while i < valores.len() {
        total += valores[i] * valores[i];
        i += 1;
    }
    total
}

fn palavras_compridas(texto: &str, minimo: usize) -> Vec<&str> {
    texto.split_whitespace().filter(|p| p.len() >= minimo).collect()
}

fn todos_positivos(valores: &[i32]) -> bool {
    valores.iter().all(|v| *v > 0)
}

fn main() {}
