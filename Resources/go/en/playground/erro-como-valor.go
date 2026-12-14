package main

import (
	"fmt"
	"strconv"
)

func main() {
	for _, text := range []string{"42", "4x2", "-7"} {
		n, err := strconv.Atoi(text)
		if err != nil {
			fmt.Println("didn't work:", err)
			continue
		}
		fmt.Println("twice that is", n*2)
	}
}
