// Funciona, mas cada função é um laço com variáveis de apoio. Reescreva com
// iteradores, sem for: os testes continuam os mesmos.

fn sum_of_squares(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        total += v * v;
    }
    total
}

fn long_words(text: &str, min: usize) -> Vec<&str> {
    let mut result = Vec::new();
    for word in text.split_whitespace() {
        if word.chars().count() >= min {
            result.push(word);
        }
    }
    result
}

fn all_positive(values: &[i32]) -> bool {
    for v in values {
        if *v <= 0 {
            return false;
        }
    }
    true
}

fn main() {
    println!("{}", sum_of_squares(&[1, 2, 3]));
    println!("{:?}", long_words("o sabiá cantou na palmeira", 5));
    println!("{}", all_positive(&[3, 1, 4]));
}
