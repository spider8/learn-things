fn relatorio(notas: &mut Vec<u32>, extra: u32) -> String {
    let maior = *notas.iter().max().unwrap();
    notas.push(extra);
    format!("maior antes: {maior}; agora: {notas:?}")
}

fn main() {
    let mut notas = vec![7, 9, 4];
    println!("{}", relatorio(&mut notas, 10));
}
