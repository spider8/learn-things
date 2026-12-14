use std::mem::size_of_val;
use std::rc::Rc;
use std::sync::Arc;

fn main() {
    let b = Box::new([1u64; 8]);
    let rc1 = Rc::new(String::from("compartilhado"));
    let rc2 = Rc::clone(&rc1);
    let fraco = Rc::downgrade(&rc1);
    let arc1 = Arc::new(42i64);
    let arc2 = Arc::clone(&arc1);

    println!("Box<[u64; 8]>: pilha = {} B, dado no heap = {} B, ptr = {:p}", size_of_val(&b), size_of_val(&*b), &*b);
    println!("Rc<String>   : pilha = {} B, ptr1 == ptr2? {}, strong = {}, weak = {}",
        size_of_val(&rc1), Rc::ptr_eq(&rc1, &rc2), Rc::strong_count(&rc1), Rc::weak_count(&rc1));
    println!("Weak ativo?  : {}", fraco.upgrade().is_some());
    println!("Arc<i64>     : pilha = {} B, ptr1 == ptr2? {}, strong = {}",
        size_of_val(&arc1), Arc::ptr_eq(&arc1, &arc2), Arc::strong_count(&arc1));
}
