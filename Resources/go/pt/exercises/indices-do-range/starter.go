package main

import "fmt"

func main() {
	for i, r := range "nó!" {
		fmt.Println(i, string(r))
	}
}
