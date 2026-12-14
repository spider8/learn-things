#[derive(Debug, PartialEq, Eq)]
pub enum CalcError { DivisionByZero, InvalidSyntax }

#[derive(Clone, Copy, PartialEq)]
enum Tok { Num(f64), Plus, Minus, Star, Slash, LParen, RParen }

fn tokenize(s: &str) -> Result<Vec<Tok>, CalcError> {
    let (mut out, b, mut i) = (Vec::new(), s.as_bytes(), 0);
    while i < b.len() {
        match b[i] {
            b' ' | b'\t' => i += 1,
            b'+' => { out.push(Tok::Plus); i += 1; }
            b'-' => { out.push(Tok::Minus); i += 1; }
            b'*' => { out.push(Tok::Star); i += 1; }
            b'/' => { out.push(Tok::Slash); i += 1; }
            b'(' => { out.push(Tok::LParen); i += 1; }
            b')' => { out.push(Tok::RParen); i += 1; }
            b'0'..=b'9' | b'.' => {
                let start = i;
                while i < b.len() && (b[i].is_ascii_digit() || b[i] == b'.') { i += 1; }
                let n: f64 = s[start..i].parse().map_err(|_| CalcError::InvalidSyntax)?;
                out.push(Tok::Num(n));
            }
            _ => return Err(CalcError::InvalidSyntax),
        }
    }
    Ok(out)
}

struct Parser { toks: Vec<Tok>, pos: usize }

impl Parser {
    fn peek(&self) -> Option<Tok> { self.toks.get(self.pos).copied() }
    fn next(&mut self) -> Option<Tok> { let t = self.peek()?; self.pos += 1; Some(t) }
    fn expr(&mut self) -> Result<f64, CalcError> {
        let mut v = self.term()?;
        while let Some(op @ (Tok::Plus | Tok::Minus)) = self.peek() {
            self.next();
            let r = self.term()?;
            v = if op == Tok::Plus { v + r } else { v - r };
        }
        Ok(v)
    }
    fn term(&mut self) -> Result<f64, CalcError> {
        let mut v = self.factor()?;
        while let Some(op @ (Tok::Star | Tok::Slash)) = self.peek() {
            self.next();
            let r = self.factor()?;
            if op == Tok::Slash {
                if r == 0.0 { return Err(CalcError::DivisionByZero); }
                v /= r;
            } else {
                v *= r;
            }
        }
        Ok(v)
    }
    fn factor(&mut self) -> Result<f64, CalcError> {
        match self.next() {
            Some(Tok::Num(n)) => Ok(n),
            Some(Tok::Minus) => Ok(-self.factor()?),
            Some(Tok::LParen) => {
                let v = self.expr()?;
                if self.next() != Some(Tok::RParen) { return Err(CalcError::InvalidSyntax); }
                Ok(v)
            }
            _ => Err(CalcError::InvalidSyntax),
        }
    }
}

pub fn evaluate(input: &str) -> Result<f64, CalcError> {
    let toks = tokenize(input)?;
    if toks.is_empty() { return Err(CalcError::InvalidSyntax); }
    let mut p = Parser { toks, pos: 0 };
    let r = p.expr()?;
    if p.pos != p.toks.len() { return Err(CalcError::InvalidSyntax); }
    Ok(r)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn precedence_and_parens() {
        assert_eq!(evaluate("2 + 3 * 4"), Ok(14.0));
        assert_eq!(evaluate("-(2 + 3) * 4"), Ok(-20.0));
        assert_eq!(evaluate("10 / 0"), Err(CalcError::DivisionByZero));
    }
}
