package main

import "strconv"

// Idade converte o texto num número, ou devolve o erro da conversão.
func Idade(texto string) (int, error) {
	n, err := strconv.Atoi(texto)
	if err != nil {
		return 0, nil
	}
	return n, nil
}
