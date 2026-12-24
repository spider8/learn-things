package main

import "fmt"

func main() {
	base := make([]int, 3, 10)
	a := append(base, 1)
	b := append(base, 2) // escreve na mesma posição que o append de cima usou
	fmt.Println(a, b)
	fmt.Println(len(base), cap(base))
}
