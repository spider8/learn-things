// Devolve o menor múltiplo, e percorre a lista inteira.
fn primeiro(v: &[i32]) -> Option<i32> {
    v.iter().copied().filter(|x| x % 7 == 0).min()
}

fn main() {}
