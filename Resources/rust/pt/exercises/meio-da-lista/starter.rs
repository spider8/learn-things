// Implemente as duas funções. Nenhuma delas copia os itens.

fn soma(valores: &[i32]) -> i32 {
    0
}

fn sem_as_pontas(valores: &[i32]) -> &[i32] {
    valores
}

fn main() {
    let notas = [3, 7, 9, 4, 10];
    let meio = sem_as_pontas(&notas);
    println!("{meio:?} somam {}", soma(meio));
}
