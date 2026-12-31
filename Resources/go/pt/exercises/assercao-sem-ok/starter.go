package main

import "fmt"

func main() {
	var price any = 10
	p := price.(float64)
	fmt.Println(p - 0.5)
}
