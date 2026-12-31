// Faça compilar: a macro chama a si mesma com um valor a menos e nunca para.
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
