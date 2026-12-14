package main

import "fmt"

func main() {
	scores := []int{10, 20, 30}
	i := len(scores)
	fmt.Println("the last one is", scores[i-1])
	fmt.Println("and after it comes", scores[i])
}
