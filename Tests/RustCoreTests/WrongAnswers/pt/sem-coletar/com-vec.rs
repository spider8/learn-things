fn primeiro(v: &[i32]) -> Option<i32> {
    let mut todos = vec![];
    for &x in v {
        if x % 7 == 0 { todos.push(x); }
    }
    todos.first().copied()
}

fn main() {}
