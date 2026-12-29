macro_rules! maior {
    ($unico:expr) => { $unico };
    ($primeiro:expr, $($resto:expr),+) => {{
        if $primeiro > maior!($($resto),+) { $primeiro } else { maior!($($resto),+) }
    }};
}

fn main() {
    println!("{}", maior!(3, 9, 4));
}
