mod jogo {
    pub struct Placar {
        pub casa: u32,
        pub visitante: u32,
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
            format!("{} x {}", self.casa, self.visitante)
        }
    }
}

fn main() {
    let mut placar = jogo::Placar::novo();
    placar.gol_da_casa();
    placar.gol_do_visitante();
    placar.gol_da_casa();
    println!("{}", placar.texto());
}
