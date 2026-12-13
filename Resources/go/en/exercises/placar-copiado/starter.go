package main

import "fmt"

type Score struct {
	Home, Away int
}

func main() {
	first := Score{Home: 1, Away: 0}
	final := first
	final.Away = 2
	fmt.Println(first, final, first == final)
}
