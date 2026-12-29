package main

import "fmt"

type Card struct{ Name string }

func main() {
	cards := []Card{{"Ana"}}
	p := &cards[0]
	cards = append(cards, Card{"Bia"})
	p.Name = "Zoe"
	fmt.Println(cards[0].Name, p.Name)
}
