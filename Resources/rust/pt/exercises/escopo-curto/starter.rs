fn mais_longa<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let fora = String::from("bem comprida");
    let resultado;
    {
        let dentro = String::from("curta");
        resultado = mais_longa(&fora, &dentro);
    }
    println!("{resultado}");
}
