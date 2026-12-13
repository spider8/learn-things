import CodeUI
import LearnCore

/// O script inicial do Rascunho do Shell e os exemplos curtos do painel.
enum ShellSamples {
    static func starter(_ language: AppLanguage) -> String {
        language == .pt ? """
        #!/bin/bash
        # Os arquivos de exemplo do curso estão na pasta: experimente ls, grep, sort…
        nome=${1:-mundo}
        echo "Olá, $nome!"
        echo "Esta pasta tem $(ls | wc -l | tr -d ' ') arquivos."

        """ : """
        #!/bin/bash
        # The course's sample files are in the folder: try ls, grep, sort…
        name=${1:-world}
        echo "Hello, $name!"
        echo "This folder has $(ls | wc -l | tr -d ' ') files."

        """
    }

    static func samples(_ language: AppLanguage) -> [PlaygroundSample] {
        language == .pt ? portugueseSamples : englishSamples
    }

    static let englishSamples: [PlaygroundSample] = [
        PlaygroundSample(title: "Hello, world", code: starter(.en)),
        PlaygroundSample(title: "Read lines from standard input", code: """
        #!/bin/bash
        # Each line typed in Input arrives here, one per turn of the loop.
        n=0
        while IFS= read -r line; do
          n=$((n + 1))
          printf '%2d: %s\\n' "$n" "$line"
        done
        echo "$n lines"

        """, input: "first line\n  indented line\nlast line\n"),
        PlaygroundSample(title: "The most common words", code: """
        #!/bin/bash
        # One word per line, lowercase, counted and sorted by count.
        tr -cs '[:alpha:]' '\\n' < poem.txt |
          tr '[:upper:]' '[:lower:]' |
          sort | uniq -c | sort -rn | head -5

        """),
        PlaygroundSample(title: "Busiest addresses in a log", code: """
        #!/bin/bash
        awk '{ print $1 }' access.log | sort | uniq -c | sort -rn | head -3

        """),
        PlaygroundSample(title: "Arguments and exit status", code: """
        #!/bin/bash
        if [ $# -eq 0 ]; then
          echo "usage: $0 file..." >&2
          exit 2
        fi
        for f in "$@"; do
          if [ -f "$f" ]; then
            echo "$f: $(wc -l < "$f" | tr -d ' ') lines"
          else
            echo "$f: no such file" >&2
          fi
        done

        """, arguments: "poem.txt missing.txt"),
        PlaygroundSample(title: "The unquoted variable", code: """
        #!/bin/bash
        file="my notes.txt"
        echo "some notes" > "$file"
        # Without quotes, the name splits in two: wc gets "my" and "notes.txt".
        wc -l $file
        wc -l "$file"

        """),
    ]

    static let portugueseSamples: [PlaygroundSample] = [
        PlaygroundSample(title: "Olá, mundo", code: starter(.pt)),
        PlaygroundSample(title: "Ler linhas da entrada", code: """
        #!/bin/bash
        # Cada linha escrita em Entrada chega aqui, uma por volta do laço.
        n=0
        while IFS= read -r linha; do
          n=$((n + 1))
          printf '%2d: %s\\n' "$n" "$linha"
        done
        echo "$n linhas"

        """, input: "primeira linha\n  linha recuada\núltima linha\n"),
        PlaygroundSample(title: "As palavras mais comuns", code: """
        #!/bin/bash
        # Uma palavra por linha, em minúsculas, contadas e em ordem de contagem.
        tr -cs '[:alpha:]' '\\n' < poema.txt |
          tr '[:upper:]' '[:lower:]' |
          sort | uniq -c | sort -rn | head -5

        """),
        PlaygroundSample(title: "Os endereços que mais acessam", code: """
        #!/bin/bash
        awk '{ print $1 }' access.log | sort | uniq -c | sort -rn | head -3

        """),
        PlaygroundSample(title: "Argumentos e código de saída", code: """
        #!/bin/bash
        if [ $# -eq 0 ]; then
          echo "uso: $0 arquivo..." >&2
          exit 2
        fi
        for f in "$@"; do
          if [ -f "$f" ]; then
            echo "$f: $(wc -l < "$f" | tr -d ' ') linhas"
          else
            echo "$f: não existe" >&2
          fi
        done

        """, arguments: "poema.txt sumiu.txt"),
        PlaygroundSample(title: "A variável sem aspas", code: """
        #!/bin/bash
        arquivo="minhas notas.txt"
        echo "umas notas" > "$arquivo"
        # Sem aspas, o nome vira dois: o wc recebe "minhas" e "notas.txt".
        wc -l $arquivo
        wc -l "$arquivo"

        """),
    ]
}
