package main

import "fmt"

const (
	A = iota * 10
	B
	_
	D
	E = "e"
	F
	G = iota
)

func main() {
	fmt.Println(A, B, D, E, F, G)
}
