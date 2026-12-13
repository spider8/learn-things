fn relatorio(notas: &mut Vec<u32>, extra: u32) -> String {
    notas.push(extra);
    let maior = notas.iter().max().unwrap();
    format!("maior antes: {maior}; agora: {notas:?}")
}

fn main() {}
