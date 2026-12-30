fn lider<'a>(v: &[(&'a str, u32)], min: u32) -> Option<&'a str> {
    let mut melhor = 0;
    let mut nome = None;
    for &(n, pontos) in v {
        if pontos >= min && pontos > melhor {
            melhor = pontos;
            nome = Some(n);
        }
    }
    nome
}

fn main() {
    println!("{:?}", lider(&[("Ana", 8), ("Max", 9)], 5));
}
