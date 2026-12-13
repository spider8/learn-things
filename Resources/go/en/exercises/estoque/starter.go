package main

import "fmt"

func main() {
	stock := 3
	if stock {
		fmt.Println("in stock")
	} else {
		fmt.Println("sold out")
	}
}
