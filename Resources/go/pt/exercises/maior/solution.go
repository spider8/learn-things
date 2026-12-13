package main

// Maior devolve o maior número de v e true, ou 0 e false se v estiver vazia.
func Maior(v []int) (int, bool) {
	if len(v) == 0 {
		return 0, false
	}
	maior := v[0]
	for _, n := range v[1:] {
		if n > maior {
			maior = n
		}
	}
	return maior, true
}
