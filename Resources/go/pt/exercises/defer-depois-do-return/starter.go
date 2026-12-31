package main

import "fmt"

func NamedPrice() (r int) {
	defer func() { r *= 2 }()
	return 21
}

func UnnamedPrice() int {
	r := 21
	defer func() { r *= 2 }()
	return r
}

func main() {
	fmt.Println(NamedPrice(), UnnamedPrice())
}
