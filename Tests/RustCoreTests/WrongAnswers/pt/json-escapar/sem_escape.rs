struct Registro { nome: String, ativo: bool, pontos: i32 }
fn escapar_string(s: &str) -> String { format!("\"{s}\"") }
fn para_json(r: &Registro) -> String {
    format!("{{\"nome\":{},\"ativo\":{},\"pontos\":{}}}", escapar_string(&r.nome), r.ativo, r.pontos)
}
