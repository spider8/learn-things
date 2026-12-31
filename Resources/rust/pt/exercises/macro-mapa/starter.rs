macro_rules! map {
    ( $( $t:tt )* ) => {
        std::collections::HashMap::new()
    };
}

fn main() {
    let m: std::collections::HashMap<&str, i32> = map! { "a" => 1 };
    println!("{}", m.len());
}
