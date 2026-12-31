package main

import "fmt"

func main() {
	reply := make(chan int)
	reply <- 42
	fmt.Println(<-reply)
}
