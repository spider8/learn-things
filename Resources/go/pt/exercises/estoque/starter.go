package main

import "fmt"

func main() {
	stock := 3
	if stock {
		fmt.Println("tem no estoque")
	} else {
		fmt.Println("esgotado")
	}
}
