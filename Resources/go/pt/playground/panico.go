package main

import "fmt"

func main() {
	notas := []int{10, 20, 30}
	i := len(notas)
	fmt.Println("a última é", notas[i-1])
	fmt.Println("e depois dela vem", notas[i])
}
