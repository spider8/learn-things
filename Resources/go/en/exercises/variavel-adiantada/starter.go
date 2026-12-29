package main

import "fmt"

var total = announce("total", price*amount)

var price = announce("price", 5)

var amount = announce("amount", 3)

func init() {
	fmt.Print("init ", total, "; ")
}

func announce(name string, value int) int {
	fmt.Print(name, " ", value, "; ")
	return value
}

func main() {
	fmt.Println("main", total)
}
