fn resumo<'a>(totais: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let filtered: Vec<_> = totais.iter().copied().filter(|&(_, t)| t >= min && t <= max).collect();
    let lines = filtered.iter().map(|(n, t)| format!("{n}: {t}")).collect();
    let best = filtered.iter().max_by_key(|(_, t)| *t).map(|(n, _)| *n);
    (lines, best)
}

fn main() {
    println!("{:?}", resumo(&[("Lua", -3), ("Sol", 20)], -10, 30));
}
