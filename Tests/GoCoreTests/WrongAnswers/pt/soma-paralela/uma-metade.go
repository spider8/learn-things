package main

var somar = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// Recebe só uma das duas somas parciais.
func SomaParalela(v []int) int {
	meio := len(v) / 2
	parciais := make(chan int, 2)
	go func() { parciais <- somar(v[:meio]) }()
	go func() { parciais <- somar(v[meio:]) }()
	return <-parciais
}
