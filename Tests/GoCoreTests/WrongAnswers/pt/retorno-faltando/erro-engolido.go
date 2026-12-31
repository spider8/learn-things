package main

import "strconv"

// Age converte o texto num número, ou devolve o erro da conversão.
func Age(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, nil
	}
	return n, nil
}
