struct Aviso(&'static str);

impl Drop for Aviso {
    fn drop(&mut self) {
        println!("{}", self.0);
    }
}

fn main() {
    let a = Aviso("a");
    let mut _b = Aviso("b1");
    _b = Aviso("b2");
    let _ = Aviso("sem nome");
    let _c = Aviso("c");
    drop(a);
    println!("fim");
}
