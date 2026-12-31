package main

import "fmt"

func main() {
	balance := 100
	deposit := 50
	if deposit > 0 {
		balance := balance + deposit
		fmt.Println("dentro:", balance)
	}
	fmt.Println("fora:", balance)
}
