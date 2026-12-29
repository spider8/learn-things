macro_rules! largest {
    ($_only:expr) => { 0 };
    ($first:expr, $($rest:expr),+) => {{
        let a = $first;
        let b = largest!($($rest),+);
        if a > b { a } else { b }
    }};
}

fn main() {
    println!("{}", largest!(3, 9, 4));
}
