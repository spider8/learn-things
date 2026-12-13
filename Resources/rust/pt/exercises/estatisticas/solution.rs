const MEDIA: f64 = 6.0;

fn total_aprovados(notas: &[f64]) -> usize {
    notas.iter().filter(|n| **n >= MEDIA).count()
}

fn media_dos_aprovados(notas: &[f64]) -> Option<f64> {
    let aprovados: Vec<f64> = notas.iter().copied().filter(|n| *n >= MEDIA).collect();
    if aprovados.is_empty() {
        return None;
    }
    Some(aprovados.iter().sum::<f64>() / aprovados.len() as f64)
}

fn nomes_com_inicial(nomes: &[&str], letra: char) -> Vec<String> {
    let inicial = letra.to_lowercase().to_string();
    nomes
        .iter()
        .filter(|nome| nome.to_lowercase().starts_with(&inicial))
        .map(|nome| nome.to_uppercase())
        .collect()
}

fn main() {
    let notas = [8.0, 5.5, 7.0, 9.5, 4.0];
    println!("{} {:?}", total_aprovados(&notas), media_dos_aprovados(&notas));
    println!("{:?}", nomes_com_inicial(&["ana", "Beto", "alice", "caio"], 'a'));
}
