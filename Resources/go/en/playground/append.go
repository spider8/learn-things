package main

import "fmt"

func main() {
	base := make([]int, 3, 10)
	a := append(base, 1)
	b := append(base, 2) // writes to the same position the append above used
	fmt.Println(a, b)
	fmt.Println(len(base), cap(base))
}
