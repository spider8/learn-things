package main

import "fmt"

func main() {
	for i, r := range "né!" {
		fmt.Println(i, string(r))
	}
}
