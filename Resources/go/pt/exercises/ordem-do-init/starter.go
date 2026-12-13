package main

import "fmt"

func main() {
	fmt.Println("main: porta", porta)
}

func init() {
	fmt.Println("init")
}

var porta = carregar()

func carregar() int {
	fmt.Println("config")
	return 8080
}
