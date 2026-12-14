#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Temperature(f64);

impl Temperature {
    pub fn celsius(c: f64) -> Self {
        Self(c)
    }

    pub fn as_celsius(self) -> f64 {
        self.0
    }

    pub fn as_fahrenheit(self) -> f64 {
        self.0 * 9.0 / 5.0 + 32.0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn freezing_and_boiling() {
        assert_eq!(Temperature::celsius(0.0).as_fahrenheit(), 32.0);
        assert_eq!(Temperature::celsius(100.0).as_fahrenheit(), 212.0);
    }
}
