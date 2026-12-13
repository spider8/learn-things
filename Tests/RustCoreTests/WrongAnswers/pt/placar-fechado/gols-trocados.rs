mod jogo {
    pub struct Placar {
        casa: u32,
        visitante: u32,
    }

    impl Placar {
        pub fn novo() -> Placar {
            Placar { casa: 0, visitante: 0 }
        }

        pub fn gol_da_casa(&mut self) {
            self.casa += 1;
        }

        pub fn gol_do_visitante(&mut self) {
            self.visitante += 1;
        }

        pub fn texto(&self) -> String {
            format!("{} x {}", self.visitante, self.casa)
        }
    }
}

fn main() {}
