// Implemente as duas funções devolvendo trechos do próprio texto, sem criar String.

fn first_word(text: &str) -> &str {
    text
}

fn last_word(text: &str) -> &str {
    text
}

fn main() {
    let sentence = String::from("emprestar é barato");
    println!("[{}] [{}]", first_word(&sentence), last_word(&sentence));
}
