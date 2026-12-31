fn largest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    let mut answer = list.first()?;
    for item in list {
        if item > answer {
            answer = item;
        }
    }
    Some(answer)
}

// Copiou o maior e esqueceu de virar a comparação.
fn smallest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    largest(list)
}

fn main() {}
