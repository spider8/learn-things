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
	// The order changes from one run to the next: each goroutine finishes when it can.
	for range 5 {
		fmt.Println(<-out)
	}
}
