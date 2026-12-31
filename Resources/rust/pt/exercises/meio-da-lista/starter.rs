// Implemente as duas funções. Nenhuma delas copia os itens.

fn sum(values: &[i32]) -> i32 {
    0
}

fn without_ends(values: &[i32]) -> &[i32] {
    values
}

fn main() {
    let scores = [3, 7, 9, 4, 10];
    let middle = without_ends(&scores);
    println!("{middle:?} somam {}", sum(middle));
}
