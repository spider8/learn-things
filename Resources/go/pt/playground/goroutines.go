package main

import "fmt"

func quadrado(n int, saida chan<- string) {
	saida <- fmt.Sprintf("%d² = %d", n, n*n)
}

func main() {
	saida := make(chan string)
	for n := 1; n <= 5; n++ {
		go quadrado(n, saida)
	}
	// A ordem muda de uma execução para outra: cada goroutine termina quando dá.
	for range 5 {
		fmt.Println(<-saida)
	}
}
