package main

import "fmt"

func PrecoComNome() (r int) {
	defer func() { r *= 2 }()
	return 21
}

func PrecoSemNome() int {
	r := 21
	defer func() { r *= 2 }()
	return r
}

func main() {
	fmt.Println(PrecoComNome(), PrecoSemNome())
}
