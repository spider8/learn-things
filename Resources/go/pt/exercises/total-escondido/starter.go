package main

import "fmt"

func main() {
	saldo := 100
	deposito := 50
	if deposito > 0 {
		saldo := saldo + deposito
		fmt.Println("dentro:", saldo)
	}
	fmt.Println("fora:", saldo)
}
