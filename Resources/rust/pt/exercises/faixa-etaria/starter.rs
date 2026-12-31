fn group(age: u32) -> &'static str {
    match age {
        0..=12 => "criança",
        0..=17 => "adolescente",
        13..=19 => "jovem",
        _ => "adulto",
    }
}

fn main() {
    println!("{}", group(17));
}
