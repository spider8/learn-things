package main

var somar = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// SomaParalela soma v em duas goroutines, uma para cada metade.
func SomaParalela(v []int) int {
	return 0
}
