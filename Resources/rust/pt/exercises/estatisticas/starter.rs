// Implemente com iteradores: iter, filter, map, sum, count, max_by...

fn total_aprovados(notas: &[f64]) -> usize {
    0
}

fn media_dos_aprovados(notas: &[f64]) -> Option<f64> {
    None
}

fn nomes_com_inicial(nomes: &[&str], letra: char) -> Vec<String> {
    Vec::new()
}

fn main() {
    let notas = [8.0, 5.5, 7.0, 9.5, 4.0];
    println!("{} {:?}", total_aprovados(&notas), media_dos_aprovados(&notas));
    println!("{:?}", nomes_com_inicial(&["ana", "Beto", "alice", "caio"], 'a'));
}
