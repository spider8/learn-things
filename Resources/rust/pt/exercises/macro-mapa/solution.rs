macro_rules! mapa {
    ( $( $k:expr => $v:expr ),* $(,)? ) => {{
        #[allow(unused_mut)]
        let mut m = std::collections::HashMap::new();
        $( m.insert($k, $v); )*
        m
    }};
}

fn main() {
    let m = mapa! { "a" => 1, "b" => 2 };
    println!("{}", m.len());
}
