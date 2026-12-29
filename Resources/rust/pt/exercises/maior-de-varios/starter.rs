// Faça compilar: a macro chama a si mesma com um valor a menos e nunca para.
macro_rules! maior {
    ($primeiro:expr, $($resto:expr),+) => {{
        let a = $primeiro;
        let b = maior!($($resto),+);
        if a > b { a } else { b }
    }};
}

fn main() {
    println!("{}", maior!(3, 9, 4));
}
