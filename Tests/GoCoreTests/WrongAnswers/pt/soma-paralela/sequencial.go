package main

var somar = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// Soma as duas metades, mas uma depois da outra, sem goroutines.
func SomaParalela(v []int) int {
	meio := len(v) / 2
	return somar(v[:meio]) + somar(v[meio:])
}
