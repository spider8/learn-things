package main

import "fmt"

func main() {
	meal := "café"
	defer fmt.Println("1:", meal)
	meal = "almoço"
	defer fmt.Println("2:", meal)
	meal = "jantar"
	fmt.Println("3:", meal)
}
