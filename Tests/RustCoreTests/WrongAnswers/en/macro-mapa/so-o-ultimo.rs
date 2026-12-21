// Builds a new map on every repetition: only the last pair survives.
macro_rules! map {
    ( $( $k:expr => $v:expr ),* $(,)? ) => {{
        #[allow(unused_mut, unused_assignments)]
        let mut m = std::collections::HashMap::new();
        $( m = std::collections::HashMap::from([($k, $v)]); )*
        m
    }};
}

fn main() {}
