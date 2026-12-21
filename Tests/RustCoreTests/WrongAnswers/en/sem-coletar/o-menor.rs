// Returns the smallest multiple, and walks the whole list.
fn first(v: &[i32]) -> Option<i32> {
    v.iter().copied().filter(|x| x % 7 == 0).min()
}

fn main() {}
