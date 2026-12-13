package main

import "fmt"

func main() {
	var preco any = 10
	p := preco.(float64)
	fmt.Println(p - 0.5)
}
