struct Notice(&'static str);

impl Drop for Notice {
    fn drop(&mut self) {
        println!("{}", self.0);
    }
}

fn store(_notice: Notice) {
    println!("guardou");
}

fn main() {
    let _a = Notice("a");
    let b = Notice("b");
    let _c = Notice("c");
    store(b);
    println!("fim");
}
