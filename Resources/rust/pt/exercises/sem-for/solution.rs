fn soma_dos_quadrados(valores: &[i32]) -> i32 {
    valores.iter().map(|v| v * v).sum()
}

fn palavras_compridas(texto: &str, minimo: usize) -> Vec<&str> {
    texto.split_whitespace().filter(|p| p.chars().count() >= minimo).collect()
}

fn todos_positivos(valores: &[i32]) -> bool {
    valores.iter().all(|v| *v > 0)
}

fn main() {
    println!("{}", soma_dos_quadrados(&[1, 2, 3]));
    println!("{:?}", palavras_compridas("o sabiá cantou na palmeira", 5));
    println!("{}", todos_positivos(&[3, 1, 4]));
}
