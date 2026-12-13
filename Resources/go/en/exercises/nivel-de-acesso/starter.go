package main

import "fmt"

func main() {
	level := 2
	switch level {
	case 1:
		fmt.Println("read")
	case 2:
		fmt.Println("write")
		fallthrough
	case 3:
		fmt.Println("admin")
	default:
		fmt.Println("none")
	}
}
