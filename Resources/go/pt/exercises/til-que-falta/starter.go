package main

import "fmt"

type Numero interface {
	int | float64
}

func Soma[T Numero](valores []T) T {
	var total T
	for _, v := range valores {
		total += v
	}
	return total
}

type Reais float64

func main() {
	fmt.Println(Soma([]int{1, 2}))
	fmt.Println(Soma([]Reais{9.5, 0.5}))
}
