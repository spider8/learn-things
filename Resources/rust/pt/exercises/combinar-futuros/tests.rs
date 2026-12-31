use super::*;

/// Avança os dois futuros de forma intercalada e não consulta de novo quem já terminou
#[test]
fn case_1() {
    use std::cell::RefCell;
    use std::rc::Rc;

    struct Step { id: &'static str, left: usize, done: bool, log: Rc<RefCell<Vec<&'static str>>> }
    impl Future for Step {
        type Output = &'static str;
        fn poll(mut self: Pin<&mut Self>, _cx: &mut Context<'_>) -> Poll<Self::Output> {
            assert!(!self.done, "polled after Ready");
            self.log.borrow_mut().push(self.id);
            if self.left == 0 {
                self.done = true;
                Poll::Ready(self.id)
            } else {
                self.left -= 1;
                Poll::Pending
            }
        }
    }

    let log = Rc::new(RefCell::new(Vec::new()));
    let a = Step { id: "A", left: 1, done: false, log: Rc::clone(&log) };
    let b = Step { id: "B", left: 2, done: false, log: Rc::clone(&log) };
    assert_eq!(join_pair(a, b), ("A", "B"));
    assert_eq!(*log.borrow(), vec!["A", "B", "A", "B", "B"]);

    let log = Rc::new(RefCell::new(Vec::new()));
    let a = Step { id: "A", left: 2, done: false, log: Rc::clone(&log) };
    let b = Step { id: "B", left: 1, done: false, log: Rc::clone(&log) };
    assert_eq!(join_pair(a, b), ("A", "B"));
    assert_eq!(*log.borrow(), vec!["A", "B", "A", "B", "A"]);
}

/// Funciona com futuros prontos de tipos diferentes
#[test]
fn case_2() {
    assert_eq!(join_pair(std::future::ready(10), std::future::ready("ok")), (10, "ok"));
}
