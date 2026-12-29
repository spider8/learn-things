## Arquivos e persistência

Os programas anteriores perdiam os dados ao terminar. O módulo `std::fs` lê e grava arquivos no disco, enquanto `std::path::Path` e `PathBuf` manipulam caminhos sem depender de barras fixas (`/` ou `\`).

`Path` está para o nome de um arquivo como `str` está para um texto, e não são a mesma coisa. Um nome no disco pode ter bytes que não formam UTF-8 válido. Por isso `caminho.to_str()` devolve um `Option`, e para mostrar um caminho na tela existe `caminho.display()`, que troca o que não conseguir ler por `�`.

Para arquivos pequenos, `fs::write` e `fs::read_to_string` resolvem o problema em uma linha:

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

Um arquivo grande não precisa caber inteiro na memória, e lê-lo aos poucos traz um custo novo. O programa não toca no disco: a cada `read` ou `write` ele para, passa o controle ao sistema operacional, que faz o trabalho e devolve. Essa ida e volta é uma **chamada de sistema**, e custa muito mais que copiar um byte.

O `BufReader` troca muitas idas por poucas. Ele pede um pedaço grande de uma vez, guarda num **buffer** e entrega dali. O laço lê uma linha por vez e reaproveita a mesma `String`:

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

Criar o `BufReader` não lê nada. A primeira leitura enche o buffer com o que couber, e as seguintes saem da memória até ele esvaziar. No desenho ele tem 16 bytes, para caber na tela. O de verdade tem hoje 8 KiB, um tamanho que a biblioteca padrão não promete manter.

```figure buffered-reader
O buffer pede de muito em muito e entrega de linha em linha.
```

A diferença se mede. Lendo um arquivo de 1 milhão de bytes, um de cada vez, um `File` sozinho levou 304 milissegundos nesta máquina, e o mesmo laço com um `BufReader` levou 3.

Para gravar existe o `BufWriter`, que junta as escritas pequenas e as manda de uma vez. Ele traz um cuidado novo: até o buffer encher, o que você gravou está só na memória do programa. Ao ser descartado, o `BufWriter` grava o que falta, mas o `drop` não tem como devolver um erro, e um disco cheio passaria em silêncio. Termine sempre com `flush()?`:

```rust,playground
use std::fs::{self, File};
use std::io::{BufWriter, Write};

fn main() -> std::io::Result<()> {
    let caminho = std::env::temp_dir().join(format!("learnrust-bufwriter-{}.txt", std::process::id()));
    let mut saida = BufWriter::new(File::create(&caminho)?);
    for i in 1..=3 {
        writeln!(saida, "linha {i}")?;
    }
    println!("antes do flush: {} bytes", fs::metadata(&caminho)?.len());
    saida.flush()?;
    println!("depois: {} bytes", fs::metadata(&caminho)?.len());
    fs::remove_file(&caminho)
}
```

> Cuidado com `Path::join`: se o argumento for um caminho absoluto (como `"/etc/hosts"`), `join` substitui o caminho base em vez de concatenar.

## Gravar sem estragar

Gravar por cima de um arquivo tem um intervalo perigoso: abri-lo para escrita já o esvazia, e se o programa parar antes do fim, não sobra nem a versão antiga nem a nova. A saída é escrever em um arquivo temporário na mesma pasta e, com ele pronto, trocar o nome com `fs::rename`. A troca é indivisível: quem abrir o arquivo encontra uma versão ou a outra.

Contra uma queda de energia falta um passo. O sistema também tem o seu buffer, e um `write` que deu certo pode ainda não ter chegado ao disco. `arquivo.sync_all()?` espera até chegar, e precisa vir **antes** do `rename`.

```figure safe-save
Avance um passo de cada vez e leia o que sobraria se tudo parasse ali.
```

```rust,playground
use std::fs::{self, File};
use std::io::{self, Write};
use std::path::Path;

fn salvar(caminho: &Path, texto: &str) -> io::Result<()> {
    let temporario = caminho.with_extension("json.tmp");
    let mut arquivo = File::create(&temporario)?;
    arquivo.write_all(texto.as_bytes())?;
    arquivo.sync_all()?;
    fs::rename(&temporario, caminho)
}

fn main() -> io::Result<()> {
    let caminho = std::env::temp_dir().join(format!("learnrust-config-{}.json", std::process::id()));
    salvar(&caminho, "{\"tema\":\"claro\"}")?;
    salvar(&caminho, "{\"tema\":\"escuro\"}")?;
    println!("{}", fs::read_to_string(&caminho)?);
    fs::remove_file(&caminho)
}
```

O `sync_all` é lento, porque espera o disco de verdade. Use-o no que não pode se perder, uma vez por gravação, e não a cada linha.

## Serde e JSON

Na prática, programas Rust quase sempre trocam dados em JSON usando o par `serde` e `serde_json`. O `serde` gera o código de serialização e leitura em tempo de compilação com `#[derive(Serialize, Deserialize)]`, sem reflexão em tempo de execução.

Os dois são crates, bibliotecas que não vêm com o Rust. O rustc sozinho não os acha: quem baixa e liga uma crate é o Cargo, e só as que o `Cargo.toml` declara. Por isso o exemplo abaixo não tem **Executar** aqui. Para rodá-lo, copie-o para o Rascunho, escolha **Cargo** no lugar de **rustc**, abra a aba `Cargo.toml` e ponha estas duas dependências debaixo da linha `[dependencies]`, que já está lá:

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

A primeira execução precisa de internet, para baixar as crates. Sem as linhas no `Cargo.toml`, o compilador responde E0432, *unresolved import `serde`*, no `use`, e E0433, *cannot find module or crate `serde_json`*, onde o nome aparece no meio do código.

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
- **Clippy (`cargo clippy`)** analisa centenas de padrões comuns e sugere trocas mais limpas, seguras ou rápidas, como preferir `.is_empty()` a `.len() == 0`, evitar `.clone()` desnecessário em tipos `Copy` e simplificar `match` que só olha uma variante.

```console
$ cargo fmt
$ cargo fmt --check
$ cargo clippy --all-targets -- -D warnings
```

No **Rascunho**, os botões **Formatar** e **Clippy** na barra de abas executam exatamente o `rustfmt` e o `cargo clippy` instalados na sua máquina. Experimente escrever `if v.len() == 0` no Rascunho e clicar em **Clippy** para ver o diagnóstico aparecer com link direto para a linha.
