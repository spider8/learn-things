// Make it compile: constants need their type written out.

const POINTS_PER_ANSWER = 10;
const PERFECT_BONUS = 5;

fn points(correct: u32) -> u32 {
    correct * POINTS_PER_ANSWER
}

fn points_with_bonus(correct: u32, questions: u32) -> u32 {
    if correct == questions {
        points(correct) + PERFECT_BONUS
    } else {
        points(correct)
    }
}

fn main() {
    println!("{}", points_with_bonus(10, 10));
}
