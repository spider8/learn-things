package main

var somar = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

func SomaParalela(v []int) int {
	meio := len(v) / 2
	total := 0
	c := make(chan int)
	go func() { total += somar(v[:meio]); c <- 1 }()
	go func() { total += somar(v[meio:]); c <- 1 }()
	<-c
	<-c
	return total
}
