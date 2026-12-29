package main

import "fmt"

func main() {
	c := make(chan string, 1)
	c <- "a"
	fmt.Println("enviei a")
	c <- "b"
	fmt.Println("enviei b")
	fmt.Println(<-c, <-c)
}
