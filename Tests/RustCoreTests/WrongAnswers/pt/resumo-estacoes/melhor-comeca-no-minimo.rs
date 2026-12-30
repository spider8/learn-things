fn resumo<'a>(totais: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let mut linhas = Vec::new();
    let mut maior = min;
    let mut melhor = None;
    for &(nome, soma) in totais {
        if soma >= min && soma <= max {
            linhas.push(format!("{nome}: {soma}"));
            if soma > maior {
                maior = soma;
                melhor = Some(nome);
            }
        }
    }
    (linhas, melhor)
}

fn main() {
    println!("{:?}", resumo(&[("Lua", -3), ("Sol", 20)], -10, 30));
}
