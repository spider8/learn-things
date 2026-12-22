## Arquivos e persistência

Os programas anteriores perdiam os dados ao terminar. O módulo `std::fs` lê e grava arquivos no disco, enquanto `std::path::Path` e `PathBuf` manipulam caminhos sem depender de barras fixas (`/` ou `\`).

Para arquivos pequenos, `fs::write` e `fs::read_to_string` resolvem o problema em uma linha. Quando o arquivo pode ser grande, `BufReader` e `BufWriter` evitam chamadas de sistema a cada byte.

```rust,playground
use std::fs;

fn main() -> std::io::Result<()> {
    let caminho = std::env::temp_dir().join(format!("learnrust-demo-{}.txt", std::process::id()));
    fs::write(&caminho, "tema=escuro\nidioma=pt\n")?;
    let conteudo = fs::read_to_string(&caminho)?;
    for linha in conteudo.lines() {
        println!("{linha}");
    }
    fs::remove_file(&caminho)?;
    Ok(())
}
```

Com o `BufReader`, o laço lê uma linha por vez e reaproveita a mesma `String`:

```rust,playground
use std::fs::{self, File};
use std::io::{BufRead, BufReader};

fn main() -> std::io::Result<()> {
    let caminho = std::env::temp_dir().join(format!("learnrust-bufreader-{}.txt", std::process::id()));
    fs::write(&caminho, "tema=escuro\nidioma=pt\n")?;

    let mut reader = BufReader::new(File::open(&caminho)?);
    let mut linha = String::new();
    while reader.read_line(&mut linha)? > 0 {
        print!("{linha}");
        linha.clear();
    }

    fs::remove_file(&caminho)?;
    Ok(())
}
```

```memoria
--- BufReader::new(...)
main
  reader: -> buf  pos 0, cap 8192
heap
  buf: vazio
--- primeiro read_line
main
  reader: -> buf  pos 12, cap 8192
  linha: -> s  len 12
heap
  buf: [t e m a = e s c u r o \n]
  s: [t e m a = e s c u r o \n]
```

Criar o `BufReader` não lê nada. A primeira leitura enche o buffer com o que couber, e as seguintes saem da memória até ele esvaziar; o desenho mostra só a primeira linha do arquivo. Os 8 KiB são o tamanho atual da biblioteca padrão, não uma promessa.

> Cuidado com `Path::join`: se o argumento for um caminho absoluto (como `"/etc/hosts"`), `join` substitui o caminho base em vez de concatenar.

Para não corromper um arquivo salvo caso o programa seja interrompido no meio da escrita, escreva primeiro em um arquivo temporário na mesma pasta e troque pelo definitivo com `fs::rename`.

## Serde e JSON

Na prática, programas Rust quase sempre trocam dados em JSON usando o par `serde` e `serde_json`. O `serde` gera o código de serialização e leitura em tempo de compilação com `#[derive(Serialize, Deserialize)]`, sem reflexão em tempo de execução.

Num projeto Cargo (você pode testar clicando em **Exportar Cargo…** no Rascunho), adicione as dependências em `Cargo.toml`:

```toml
[dependencies]
serde = { version = "1", features = ["derive"] }
serde_json = "1"
```

```rust,ignore
use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize)]
struct Usuario {
    nome: String,
    pontos: u32,
}

fn main() -> Result<(), serde_json::Error> {
    let u = Usuario { nome: "Ana".into(), pontos: 42 };
    let json = serde_json::to_string(&u)?;
    let de_volta: Usuario = serde_json::from_str(&json)?;
    println!("{json} -> {de_volta:?}");
    Ok(())
}
```

Mesmo sem crates externas, entender como JSON escapa caracteres especiais (`"`, `\`, `\n`) ajuda a depurar integrações e construir formatos leves na biblioteca padrão:

```rust
fn escapar_json(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            _ => out.push(c),
        }
    }
    out.push('"');
    out
}

fn main() {
    println!("{}", escapar_json("Olá, \"Rust\"\nLinha 2"));
}
```

Esse exemplo é um recorte didático, e não um escape completo: ele trata só os três casos mais comuns. Para o resultado ser sempre JSON válido, a [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html#section-7) exige escapar também todos os caracteres de controle, de U+0000 a U+001F, como o retorno de carro (`\r`) e a tabulação (`\t`). O exercício *Serializar para JSON* completa a lista.

## Clippy e Rustfmt

Escrever Rust idiomático fica muito mais rápido quando você deixa duas ferramentas oficiais revisarem seu código:

- **Rustfmt (`cargo fmt`)** formata recuos, espaços e quebras de linha segundo o padrão da comunidade. Em pipelines de CI, `cargo fmt --check` verifica se tudo está formatado sem modificar arquivos.
- **Clippy (`cargo clippy`)** analisa centenas de padrões comuns e sugere trocas mais limpas, seguras ou rápidas — como preferir `.is_empty()` a `.len() == 0`, evitar `.clone()` desnecessário em tipos `Copy` e simplificar `match` que só olha uma variante.

```console
$ cargo fmt
$ cargo fmt --check
$ cargo clippy --all-targets -- -D warnings
```

No **Rascunho**, os botões **Formatar** e **Clippy** na barra de abas executam exatamente o `rustfmt` e o `cargo clippy` instalados na sua máquina. Experimente escrever `if v.len() == 0` no Rascunho e clicar em **Clippy** para ver o diagnóstico aparecer com link direto para a linha.
