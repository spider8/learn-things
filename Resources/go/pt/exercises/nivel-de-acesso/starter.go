package main

import "fmt"

func main() {
	nivel := 2
	switch nivel {
	case 1:
		fmt.Println("leitura")
	case 2:
		fmt.Println("escrita")
		fallthrough
	case 3:
		fmt.Println("admin")
	default:
		fmt.Println("nenhum")
	}
}
