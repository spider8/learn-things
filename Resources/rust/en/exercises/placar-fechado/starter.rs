// Make it compile without making the scoreboard's fields public.

mod game {
    pub struct Scoreboard {
        home: u32,
        away: u32,
    }

    impl Scoreboard {
        pub fn new() -> Scoreboard {
            Scoreboard { home: 0, away: 0 }
        }

        fn home_goal(&mut self) {
            self.home += 1;
        }

        fn away_goal(&mut self) {
            self.away += 1;
        }

        fn text(&self) -> String {
            format!("{}-{}", self.home, self.away)
        }
    }
}

fn main() {
    let mut score = game::Scoreboard::new();
    score.home_goal();
    score.away_goal();
    score.home_goal();
    println!("{}", score.text());
}
