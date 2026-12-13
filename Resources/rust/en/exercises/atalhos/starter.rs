use std::rc::{Rc, Weak};

fn live(v: &[Weak<u32>]) -> Vec<Rc<u32>> {
    Vec::new()
}

fn main() {
    let a = Rc::new(7);
    println!("{:?}", live(&[Rc::downgrade(&a)]));
}
