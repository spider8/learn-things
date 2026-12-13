macro_rules! mapa {
    ( $( $t:tt )* ) => {
        std::collections::HashMap::new()
    };
}

fn main() {
    let m: std::collections::HashMap<&str, i32> = mapa! { "a" => 1 };
    println!("{}", m.len());
}
