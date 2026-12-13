// Faça compilar: um return devolve menos valores do que a função promete.

package main

import "strconv"

// Idade converte o texto num número, ou devolve o erro da conversão.
func Idade(texto string) (int, error) {
	n, err := strconv.Atoi(texto)
	if err != nil {
		return err
	}
	return n, nil
}
