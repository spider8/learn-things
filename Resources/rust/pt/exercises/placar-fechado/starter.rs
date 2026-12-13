// Faça compilar sem tornar públicos os campos do placar.

mod jogo {
    pub struct Placar {
        casa: u32,
        visitante: u32,
    }

    impl Placar {
        pub fn novo() -> Placar {
            Placar { casa: 0, visitante: 0 }
        }

        fn gol_da_casa(&mut self) {
            self.casa += 1;
        }

        fn gol_do_visitante(&mut self) {
            self.visitante += 1;
        }

        fn texto(&self) -> String {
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
