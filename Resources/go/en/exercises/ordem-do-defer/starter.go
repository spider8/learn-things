package main

import "fmt"

func main() {
	meal := "breakfast"
	defer fmt.Println("1:", meal)
	meal = "lunch"
	defer fmt.Println("2:", meal)
	meal = "dinner"
	fmt.Println("3:", meal)
}
