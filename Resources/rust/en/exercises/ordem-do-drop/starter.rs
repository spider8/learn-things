struct Notice(&'static str);

impl Drop for Notice {
    fn drop(&mut self) {
        println!("{}", self.0);
    }
}

fn main() {
    let a = Notice("a");
    let mut _b = Notice("b1");
    _b = Notice("b2");
    let _ = Notice("no name");
    let _c = Notice("c");
    drop(a);
    println!("end");
}
