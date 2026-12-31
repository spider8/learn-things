// Chama a si mesma para o resto: 10 - 3 - 2 vira 10 - (3 - 2).
#[derive(Debug, PartialEq, Eq)]
enum CalcError {
    DivisionByZero,
    InvalidSyntax,
}

#[derive(Debug, Clone, Copy, PartialEq)]
enum Tok { Num(f64), Plus, Minus, Star, Slash, LParen, RParen }

fn tokenize(s: &str) -> Result<Vec<Tok>, CalcError> {
    let mut out = Vec::new();
    let b = s.as_bytes();
    let mut i = 0;
    while i < b.len() {
        match b[i] {
            b' ' | b'\t' | b'\n' | b'\r' => i += 1,
            b'+' => { out.push(Tok::Plus); i += 1; }
            b'-' => { out.push(Tok::Minus); i += 1; }
            b'*' => { out.push(Tok::Star); i += 1; }
            b'/' => { out.push(Tok::Slash); i += 1; }
            b'(' => { out.push(Tok::LParen); i += 1; }
            b')' => { out.push(Tok::RParen); i += 1; }
            b'0'..=b'9' | b'.' => {
                let start = i;
                while i < b.len() && (b[i].is_ascii_digit() || b[i] == b'.') {
                    i += 1;
                }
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
    fn next(&mut self) -> Option<Tok> {
        let t = self.peek()?;
        self.pos += 1;
        Some(t)
    }
    fn parse_expr(&mut self) -> Result<f64, CalcError> {
        let left = self.parse_term()?;
        if let Some(op @ (Tok::Plus | Tok::Minus)) = self.peek() {
            self.next();
            let right = self.parse_expr()?;
            return Ok(if op == Tok::Plus { left + right } else { left - right });
        }
        Ok(left)
    }
    fn parse_term(&mut self) -> Result<f64, CalcError> {
        let mut left = self.parse_factor()?;
        while let Some(op @ (Tok::Star | Tok::Slash)) = self.peek() {
            self.next();
            let right = self.parse_factor()?;
            if op == Tok::Slash {
                if right == 0.0 { return Err(CalcError::DivisionByZero); }
                left /= right;
            } else {
                left *= right;
            }
        }
        Ok(left)
    }
    fn parse_factor(&mut self) -> Result<f64, CalcError> {
        match self.next() {
            Some(Tok::Num(n)) => Ok(n),
            Some(Tok::Minus) => Ok(-self.parse_factor()?),
            Some(Tok::LParen) => {
                let v = self.parse_expr()?;
                if self.next() != Some(Tok::RParen) {
                    return Err(CalcError::InvalidSyntax);
                }
                Ok(v)
            }
            _ => Err(CalcError::InvalidSyntax),
        }
    }
}

fn evaluate(expr: &str) -> Result<f64, CalcError> {
    let toks = tokenize(expr)?;
    if toks.is_empty() { return Err(CalcError::InvalidSyntax); }
    let mut p = Parser { toks, pos: 0 };
    let val = p.parse_expr()?;
    if p.pos != p.toks.len() {
        return Err(CalcError::InvalidSyntax);
    }
    Ok(val)
}

fn main() {
    println!("{:?}", evaluate("(2 + 3) * 4"));
}
