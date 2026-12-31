package main

import "fmt"

type Person struct {
	Name string
	Age  int
}

func (p Person) HaveBirthday() {
	p.Age++
}

func main() {
	ana := Person{Name: "Ana", Age: 30}
	ana.HaveBirthday()
	ana.HaveBirthday()
	fmt.Println(ana.Age)
}
