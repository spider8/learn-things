fn faixa(idade: u32) -> &'static str {
    match idade {
        0..=12 => "criança",
        0..=17 => "adolescente",
        13..=19 => "jovem",
        _ => "adulto",
    }
}

fn main() {
    println!("{}", faixa(17));
}
