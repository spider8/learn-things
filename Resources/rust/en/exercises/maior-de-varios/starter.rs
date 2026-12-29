// Make it compile: the macro calls itself with one value fewer and never stops.
macro_rules! largest {
    ($first:expr, $($rest:expr),+) => {{
        let a = $first;
        let b = largest!($($rest),+);
        if a > b { a } else { b }
    }};
}

fn main() {
    println!("{}", largest!(3, 9, 4));
}
