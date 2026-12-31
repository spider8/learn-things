// Faça compilar sem .clone(): o relatório deve mostrar a maior nota
// antes da nota extra e a lista com ela.

fn report(grades: &mut Vec<u32>, extra: u32) -> String {
    let highest = grades.iter().max().unwrap();
    grades.push(extra);
    format!("maior antes: {highest}; agora: {grades:?}")
}

fn main() {
    let mut grades = vec![7, 9, 4];
    println!("{}", report(&mut grades, 10));
}
