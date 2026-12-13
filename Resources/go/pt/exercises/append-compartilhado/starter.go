package main

import "fmt"

func main() {
	base := make([]int, 3, 10)
	base[0], base[1], base[2] = 1, 2, 3
	a := append(base, 4)
	b := append(base, 5)
	fmt.Println(base, a, b)
}
