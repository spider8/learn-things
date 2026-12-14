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
	meio := len(v) / 2
	parciais := make(chan int)
	go func() { parciais <- somar(v[:meio]) }()
	go func() { parciais <- somar(v[meio:]) }()
	return <-parciais + <-parciais
}
