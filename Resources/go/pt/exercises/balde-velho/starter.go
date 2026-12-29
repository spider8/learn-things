package main

import (
	"fmt"
	"strings"
)

func main() {
	r := strings.NewReader("abcdef")
	b := make([]byte, 4)
	r.Read(b)
	fmt.Println(string(b))
	r.Read(b)
	fmt.Println(string(b))
}
