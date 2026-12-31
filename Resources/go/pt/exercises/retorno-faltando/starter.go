// Faça compilar: um return devolve menos valores do que a função promete.

package main

import "strconv"

// Age converte o texto num número, ou devolve o erro da conversão.
func Age(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return err
	}
	return n, nil
}
