package main

import "fmt"

func main() {
	estoque := 3
	if estoque {
		fmt.Println("tem no estoque")
	} else {
		fmt.Println("esgotado")
	}
}
