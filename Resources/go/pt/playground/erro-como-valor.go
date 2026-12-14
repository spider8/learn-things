package main

import (
	"fmt"
	"strconv"
)

func main() {
	for _, texto := range []string{"42", "4x2", "-7"} {
		n, err := strconv.Atoi(texto)
		if err != nil {
			fmt.Println("não deu:", err)
			continue
		}
		fmt.Println("o dobro é", n*2)
	}
}
