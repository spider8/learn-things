#[derive(Debug, PartialEq, Eq)]
pub enum ErroCalc { DivisaoPorZero, SintaxeInvalida }

#[derive(Clone, Copy, PartialEq)]
enum Tok { Num(f64), Mais, Menos, Vezes, Div, Abre, Fecha }

fn tokenizar(s: &str) -> Result<Vec<Tok>, ErroCalc> {
    let (mut out, b, mut i) = (Vec::new(), s.as_bytes(), 0);
    while i < b.len() {
        match b[i] {
            b' ' | b'\t' => i += 1,
            b'+' => { out.push(Tok::Mais); i += 1; }
            b'-' => { out.push(Tok::Menos); i += 1; }
            b'*' => { out.push(Tok::Vezes); i += 1; }
            b'/' => { out.push(Tok::Div); i += 1; }
            b'(' => { out.push(Tok::Abre); i += 1; }
            b')' => { out.push(Tok::Fecha); i += 1; }
            b'0'..=b'9' | b'.' => {
                let ini = i;
                while i < b.len() && (b[i].is_ascii_digit() || b[i] == b'.') { i += 1; }
                let n: f64 = s[ini..i].parse().map_err(|_| ErroCalc::SintaxeInvalida)?;
                out.push(Tok::Num(n));
            }
            _ => return Err(ErroCalc::SintaxeInvalida),
        }
    }
    Ok(out)
}

struct Parser { toks: Vec<Tok>, pos: usize }

impl Parser {
    fn peek(&self) -> Option<Tok> { self.toks.get(self.pos).copied() }
    fn next(&mut self) -> Option<Tok> { let t = self.peek()?; self.pos += 1; Some(t) }
    fn expr(&mut self) -> Result<f64, ErroCalc> {
        let mut v = self.termo()?;
        while let Some(op @ (Tok::Mais | Tok::Menos)) = self.peek() {
            self.next();
            let d = self.termo()?;
            v = if op == Tok::Mais { v + d } else { v - d };
        }
        Ok(v)
    }
    fn termo(&mut self) -> Result<f64, ErroCalc> {
        let mut v = self.fator()?;
        while let Some(op @ (Tok::Vezes | Tok::Div)) = self.peek() {
            self.next();
            let d = self.fator()?;
            if op == Tok::Div {
                if d == 0.0 { return Err(ErroCalc::DivisaoPorZero); }
                v /= d;
            } else {
                v *= d;
            }
        }
        Ok(v)
    }
    fn fator(&mut self) -> Result<f64, ErroCalc> {
        match self.next() {
            Some(Tok::Num(n)) => Ok(n),
            Some(Tok::Menos) => Ok(-self.fator()?),
            Some(Tok::Abre) => {
                let v = self.expr()?;
                if self.next() != Some(Tok::Fecha) { return Err(ErroCalc::SintaxeInvalida); }
                Ok(v)
            }
            _ => Err(ErroCalc::SintaxeInvalida),
        }
    }
}

pub fn avaliar(entrada: &str) -> Result<f64, ErroCalc> {
    let toks = tokenizar(entrada)?;
    if toks.is_empty() { return Err(ErroCalc::SintaxeInvalida); }
    let mut p = Parser { toks, pos: 0 };
    let r = p.expr()?;
    if p.pos != p.toks.len() { return Err(ErroCalc::SintaxeInvalida); }
    Ok(r)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn precedencia_e_parenteses() {
        assert_eq!(avaliar("2 + 3 * 4"), Ok(14.0));
        assert_eq!(avaliar("-(2 + 3) * 4"), Ok(-20.0));
        assert_eq!(avaliar("10 / 0"), Err(ErroCalc::DivisaoPorZero));
    }
}
