package main

import "fmt"

func main() {
	scores := []int{10, 20, 30}
	i := len(scores)
	fmt.Println("a última é", scores[i-1])
	fmt.Println("e depois dela vem", scores[i])
}
