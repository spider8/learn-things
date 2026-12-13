package main

import "fmt"

func main() {
	var visits map[string]int
	fmt.Println(visits["home"])
	visits["contact"] = 1
	fmt.Println(visits["contact"])
}
