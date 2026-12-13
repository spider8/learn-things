// Compares each item with the previous one instead of with the largest so far.
fn largest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    let mut answer = list.first()?;
    for pair in list.windows(2) {
        if pair[1] > pair[0] {
            answer = &pair[1];
        }
    }
    Some(answer)
}

fn smallest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    let mut answer = list.first()?;
    for item in list {
        if item < answer {
            answer = item;
        }
    }
    Some(answer)
}

fn main() {}
