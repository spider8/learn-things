fn main() {
    use std::rc::Rc;
    let a = Rc::new(7);
    let w = Rc::downgrade(&a);
    let b = w.upgrade();
    drop(a);
    print!("{} ", w.upgrade().is_some());
    drop(b);
    println!("{}", w.upgrade().is_some());
}
