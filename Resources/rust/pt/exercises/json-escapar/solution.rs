struct Registro {
    nome: String,
    ativo: bool,
    pontos: i32,
}

fn escapar_string(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\t' => out.push_str("\\t"),
            _ => out.push(c),
        }
    }
    out.push('"');
    out
}

fn para_json(r: &Registro) -> String {
    format!(
        "{{\"nome\":{},\"ativo\":{},\"pontos\":{}}}",
        escapar_string(&r.nome),
        r.ativo,
        r.pontos
    )
}

fn main() {
    let r = Registro { nome: "Ana".into(), ativo: true, pontos: 10 };
    println!("{}", para_json(&r));
}
