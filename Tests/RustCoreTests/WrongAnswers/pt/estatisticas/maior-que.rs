// > em vez de >=: quem tirou exatamente 6 reprova.
fn total_aprovados(notas: &[f64]) -> usize {
    notas.iter().filter(|n| **n > 6.0).count()
}

fn media_dos_aprovados(notas: &[f64]) -> Option<f64> {
    let aprovados: Vec<f64> = notas.iter().copied().filter(|n| *n > 6.0).collect();
    if aprovados.is_empty() {
        return None;
    }
    Some(aprovados.iter().sum::<f64>() / aprovados.len() as f64)
}

fn nomes_com_inicial(nomes: &[&str], letra: char) -> Vec<String> {
    nomes.iter().filter(|nome| nome.starts_with(letra)).map(|nome| nome.to_uppercase()).collect()
}

fn main() {}
