mod a {
    pub fn nome() -> &'static str {
        "a"
    }

    pub mod b {
        pub fn nome() -> &'static str {
            "b"
        }

        pub fn quem() -> String {
            format!("{} {}", self::nome(), super::nome())
        }
    }
}

fn nome() -> &'static str {
    "raiz"
}

fn main() {
    println!("{} {}", a::b::quem(), crate::nome());
}
