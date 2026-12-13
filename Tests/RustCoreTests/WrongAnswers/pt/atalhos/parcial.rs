use std::rc::{Rc, Weak};

fn ativos(v: &[Weak<u32>]) -> Vec<Rc<u32>> {
    v.iter().filter_map(Weak::upgrade).map(|x| Rc::new(*x)).collect()
}

fn main() {
    let a = Rc::new(7);
    println!("{:?}", ativos(&[Rc::downgrade(&a)]));
}
