struct Aviso(&'static str);

impl Drop for Aviso {
    fn drop(&mut self) {
        println!("{}", self.0);
    }
}

fn guardar(_aviso: Aviso) {
    println!("guardou");
}

fn main() {
    let _a = Aviso("a");
    let b = Aviso("b");
    let _c = Aviso("c");
    guardar(b);
    println!("fim");
}
