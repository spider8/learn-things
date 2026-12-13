package main

import "fmt"

type Number interface {
	int | float64
}

func Sum[T Number](values []T) T {
	var total T
	for _, v := range values {
		total += v
	}
	return total
}

type Dollars float64

func main() {
	fmt.Println(Sum([]int{1, 2}))
	fmt.Println(Sum([]Dollars{9.5, 0.5}))
}
