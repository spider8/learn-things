package main

import "fmt"

func main() {
	var visitas map[string]int
	fmt.Println(visitas["home"])
	visitas["contato"] = 1
	fmt.Println(visitas["contato"])
}
