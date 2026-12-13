fn largest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    let mut answer = list.first()?;
    for item in list {
        if item > answer {
            answer = item;
        }
    }
    Some(answer)
}

// Copied largest and forgot to flip the comparison.
fn smallest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    largest(list)
}

fn main() {}
