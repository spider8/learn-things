package main

import "fmt"

func square(n int, out chan<- string) {
	out <- fmt.Sprintf("%d² = %d", n, n*n)
}

func main() {
	out := make(chan string)
	for n := 1; n <= 5; n++ {
		go square(n, out)
	}
	// A ordem muda de uma execução para outra: cada goroutine termina quando dá.
	for range 5 {
		fmt.Println(<-out)
	}
}
