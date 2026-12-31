package main

import "fmt"

func main() {
	var visits map[string]int
	fmt.Println(visits["home"])
	visits["contato"] = 1
	fmt.Println(visits["contato"])
}
