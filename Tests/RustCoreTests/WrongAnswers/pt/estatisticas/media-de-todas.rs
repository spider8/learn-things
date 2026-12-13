const MEDIA: f64 = 6.0;

fn total_aprovados(notas: &[f64]) -> usize {
    notas.iter().filter(|n| **n >= MEDIA).count()
}

// Divide pela quantidade de todas as notas, não só dos aprovados.
fn media_dos_aprovados(notas: &[f64]) -> Option<f64> {
    let soma: f64 = notas.iter().filter(|n| **n >= MEDIA).sum();
    if soma == 0.0 { None } else { Some(soma / notas.len() as f64) }
}

fn nomes_com_inicial(nomes: &[&str], letra: char) -> Vec<String> {
    nomes
        .iter()
        .filter(|nome| nome.to_lowercase().starts_with(letra.to_ascii_lowercase()))
        .map(|nome| nome.to_uppercase())
        .collect()
}

fn main() {}
