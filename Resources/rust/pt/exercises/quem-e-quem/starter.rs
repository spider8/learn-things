mod a {
    pub fn name() -> &'static str {
        "a"
    }

    pub mod b {
        pub fn name() -> &'static str {
            "b"
        }

        pub fn who() -> String {
            format!("{} {}", self::name(), super::name())
        }
    }
}

fn name() -> &'static str {
    "raiz"
}

fn main() {
    println!("{} {}", a::b::who(), crate::name());
}
