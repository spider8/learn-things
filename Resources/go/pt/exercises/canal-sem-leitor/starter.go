package main

import "fmt"

func main() {
	resposta := make(chan int)
	resposta <- 42
	fmt.Println(<-resposta)
}
