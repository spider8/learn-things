// Funciona, mas cada função é um laço com variáveis de apoio. Reescreva com
// iteradores, sem for: os testes continuam os mesmos.

fn soma_dos_quadrados(valores: &[i32]) -> i32 {
    let mut total = 0;
    for v in valores {
        total += v * v;
    }
    total
}

fn palavras_compridas(texto: &str, minimo: usize) -> Vec<&str> {
    let mut resultado = Vec::new();
    for palavra in texto.split_whitespace() {
        if palavra.chars().count() >= minimo {
            resultado.push(palavra);
        }
    }
    resultado
}

fn todos_positivos(valores: &[i32]) -> bool {
    for v in valores {
        if *v <= 0 {
            return false;
        }
    }
    true
}

fn main() {
    println!("{}", soma_dos_quadrados(&[1, 2, 3]));
    println!("{:?}", palavras_compridas("o sabiá cantou na palmeira", 5));
    println!("{}", todos_positivos(&[3, 1, 4]));
}
