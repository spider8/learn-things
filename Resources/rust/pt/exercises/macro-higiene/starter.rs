macro_rules! dobro_local {
    ($v:expr) => {{
        let x = 10;
        $v * 2 + x
    }};
}

fn main() {
    let x = 3;
    let y = dobro_local!(x);
    println!("{x} {y}");
}
