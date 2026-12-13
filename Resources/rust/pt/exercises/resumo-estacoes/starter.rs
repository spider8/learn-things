fn resumo<'a>(totais: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let _ = (totais, min, max);
    (Vec::new(), None)
}

fn main() {
    println!("{:?}", resumo(&[("Lua", -3), ("Sol", 20)], -10, 30));
}
