import CodeUI
import LearnCore

/// O código inicial do Rascunho do Go e os exemplos curtos do painel.
enum GoSamples {
    static func starter(_ language: AppLanguage) -> String {
        language == .pt ? """
        package main

        import "fmt"

        func main() {
        \tnome := "Gopher"
        \tidade := 16
        \tfmt.Printf("Olá, %s! Você tem %d anos.\\n", nome, idade)
        }

        """ : """
        package main

        import "fmt"

        func main() {
        \tname := "Gopher"
        \tage := 16
        \tfmt.Printf("Hello, %s! You are %d years old.\\n", name, age)
        }

        """
    }

    /// Exemplos curtos para começar, no painel.
    static func samples(_ language: AppLanguage) -> [PlaygroundSample] {
        language == .pt ? portugueseSamples : englishSamples
    }

    static let englishSamples: [PlaygroundSample] = [
        PlaygroundSample(title: "Hello, world", code: starter(.en)),
        PlaygroundSample(title: "Goroutines and a channel", code: """
        package main

        import "fmt"

        func square(n int, out chan<- string) {
        \tout <- fmt.Sprintf("%d² = %d", n, n*n)
        }

        func main() {
        \tout := make(chan string)
        \tfor n := 1; n <= 5; n++ {
        \t\tgo square(n, out)
        \t}
        \t// The order changes from one run to the next: each goroutine finishes when it can.
        \tfor range 5 {
        \t\tfmt.Println(<-out)
        \t}
        }

        """),
        PlaygroundSample(title: "The append that shares memory", code: """
        package main

        import "fmt"

        func main() {
        \tbase := make([]int, 3, 10)
        \ta := append(base, 1)
        \tb := append(base, 2) // writes to the same position a used
        \tfmt.Println(a, b)
        \tfmt.Println(len(base), cap(base))
        }

        """),
        PlaygroundSample(title: "Errors as values", code: """
        package main

        import (
        \t"fmt"
        \t"strconv"
        )

        func main() {
        \tfor _, text := range []string{"42", "4x2", "-7"} {
        \t\tn, err := strconv.Atoi(text)
        \t\tif err != nil {
        \t\t\tfmt.Println("didn't work:", err)
        \t\t\tcontinue
        \t\t}
        \t\tfmt.Println("twice that is", n*2)
        \t}
        }

        """),
        PlaygroundSample(title: "A panic at run time", code: """
        package main

        import "fmt"

        func main() {
        \tscores := []int{10, 20, 30}
        \ti := len(scores)
        \tfmt.Println("the last one is", scores[i-1])
        \tfmt.Println("and after it comes", scores[i])
        }

        """),
    ]

    static let portugueseSamples: [PlaygroundSample] = [
        PlaygroundSample(title: "Olá, mundo", code: starter(.pt)),
        PlaygroundSample(title: "Goroutines e um canal", code: """
        package main

        import "fmt"

        func quadrado(n int, saida chan<- string) {
        \tsaida <- fmt.Sprintf("%d² = %d", n, n*n)
        }

        func main() {
        \tsaida := make(chan string)
        \tfor n := 1; n <= 5; n++ {
        \t\tgo quadrado(n, saida)
        \t}
        \t// A ordem muda de uma execução para outra: cada goroutine termina quando dá.
        \tfor range 5 {
        \t\tfmt.Println(<-saida)
        \t}
        }

        """),
        PlaygroundSample(title: "O append que divide a memória", code: """
        package main

        import "fmt"

        func main() {
        \tbase := make([]int, 3, 10)
        \ta := append(base, 1)
        \tb := append(base, 2) // escreve na mesma posição que a usou
        \tfmt.Println(a, b)
        \tfmt.Println(len(base), cap(base))
        }

        """),
        PlaygroundSample(title: "Erro como valor", code: """
        package main

        import (
        \t"fmt"
        \t"strconv"
        )

        func main() {
        \tfor _, texto := range []string{"42", "4x2", "-7"} {
        \t\tn, err := strconv.Atoi(texto)
        \t\tif err != nil {
        \t\t\tfmt.Println("não deu:", err)
        \t\t\tcontinue
        \t\t}
        \t\tfmt.Println("o dobro é", n*2)
        \t}
        }

        """),
        PlaygroundSample(title: "Pânico em tempo de execução", code: """
        package main

        import "fmt"

        func main() {
        \tnotas := []int{10, 20, 30}
        \ti := len(notas)
        \tfmt.Println("a última é", notas[i-1])
        \tfmt.Println("e depois dela vem", notas[i])
        }

        """),
    ]
}
