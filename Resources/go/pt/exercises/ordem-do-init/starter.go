package main

import "fmt"

func main() {
	fmt.Println("main: porta", port)
}

func init() {
	fmt.Println("init")
}

var port = load()

func load() int {
	fmt.Println("config")
	return 8080
}
