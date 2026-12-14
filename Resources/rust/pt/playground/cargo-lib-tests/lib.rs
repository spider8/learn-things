#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Temperatura(f64);

impl Temperatura {
    pub fn celsius(c: f64) -> Self {
        Self(c)
    }

    pub fn em_celsius(self) -> f64 {
        self.0
    }

    pub fn em_fahrenheit(self) -> f64 {
        self.0 * 9.0 / 5.0 + 32.0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn congelamento_e_ebulicao() {
        assert_eq!(Temperatura::celsius(0.0).em_fahrenheit(), 32.0);
        assert_eq!(Temperatura::celsius(100.0).em_fahrenheit(), 212.0);
    }
}
