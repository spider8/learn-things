fn largest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    let mut answer = list.first()?;
    for item in list {
        if item > answer {
            answer = item;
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

fn main() {
    println!("{:?} {:?}", largest(&[3, 9, 2]), smallest(&[3, 9, 2]));
    println!("{:?} {:?}", largest(&["pear", "grape"]), smallest::<f64>(&[]));
}
