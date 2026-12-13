package main

import "fmt"

func main() {
	s := "café"
	fmt.Println(len(s), len([]rune(s)))
}
