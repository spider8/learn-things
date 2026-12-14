fn resumo<'a>(totais: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let mut linhas = Vec::new();
    let mut melhor: Option<(&'a str, i64)> = None;
    for &(nome, soma) in totais {
        if soma >= min && soma <= max {
            linhas.push(format!("{nome}: {soma}"));
            if melhor.is_none_or(|(_, m)| soma > m) {
                melhor = Some((nome, soma));
            }
        }
    }
    (linhas, melhor.map(|(n, _)| n))
}

fn main() {
    println!("{:?}", resumo(&[("Lua", -3), ("Sol", 20)], -10, 30));
}
