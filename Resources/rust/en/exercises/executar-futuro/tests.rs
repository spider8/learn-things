use super::*;

/// Returns Pending N times before Ready
#[test]
fn case_1() {
    assert_eq!(run_counting(Delay { remaining: 3, value: 99 }), (99, 4));
    assert_eq!(run_counting(Delay { remaining: 0, value: 7 }), (7, 1));
}

/// Works with any async fn
#[test]
fn case_2() {
    async fn calc() -> i32 {
        let a = Delay { remaining: 2, value: 20 }.await;
        let b = Delay { remaining: 1, value: 22 }.await;
        a + b
    }
    assert_eq!(run_counting(calc()), (42, 4));
}
