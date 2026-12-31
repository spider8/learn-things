package main

import (
	"fmt"
	"iter"
)

func Letters() iter.Seq[string] {
	return func(yield func(string) bool) {
		for _, l := range []string{"a", "b", "c"} {
			fmt.Print("produz ", l, "; ")
			if !yield(l) {
				return
			}
		}
	}
}

func main() {
	seq := Letters()
	fmt.Print("pronto; ")
	for l := range seq {
		fmt.Print("usa ", l, "; ")
		if l == "b" {
			break
		}
	}
	fmt.Println()
}
