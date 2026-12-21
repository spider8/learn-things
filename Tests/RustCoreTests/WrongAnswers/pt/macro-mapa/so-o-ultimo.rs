// Cria um mapa novo a cada repetição: só o último par sobra.
macro_rules! mapa {
    ( $( $k:expr => $v:expr ),* $(,)? ) => {{
        #[allow(unused_mut, unused_assignments)]
        let mut m = std::collections::HashMap::new();
        $( m = std::collections::HashMap::from([($k, $v)]); )*
        m
    }};
}

fn main() {}
