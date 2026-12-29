package main

import "fmt"

func main() {
	c := make(chan string, 1)
	c <- "a"
	fmt.Println("sent a")
	c <- "b"
	fmt.Println("sent b")
	fmt.Println(<-c, <-c)
}
