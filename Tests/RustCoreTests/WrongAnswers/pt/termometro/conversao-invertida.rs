mod clima {
    pub struct Temperatura {
        celsius: f64,
    }

    impl Temperatura {
        pub fn de_celsius(graus: f64) -> Option<Temperatura> {
            if graus < -273.15 { None } else { Some(Temperatura { celsius: graus }) }
        }

        // Usa a fórmula de Celsius para Fahrenheit no sentido errado.
        pub fn de_fahrenheit(graus: f64) -> Option<Temperatura> {
            Temperatura::de_celsius(graus * 9.0 / 5.0 + 32.0)
        }

        pub fn celsius(&self) -> f64 {
            self.celsius
        }

        pub fn fahrenheit(&self) -> f64 {
            self.celsius * 9.0 / 5.0 + 32.0
        }
    }
}

fn main() {}
