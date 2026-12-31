package main

import (
	"testing"
	"time"
)

// Uma lista comum
func TestOrdinary(t *testing.T) {
	check(t, "ParallelSum([1 2 3 4 5])", ParallelSum([]int{1, 2, 3, 4, 5}), 15)
}

// Uma lista grande
func TestLarge(t *testing.T) {
	v := make([]int, 1000)
	for i := range v {
		v[i] = i + 1
	}
	check(t, "ParallelSum(1..1000)", ParallelSum(v), 500500)
}

// Vazia e de um elemento
func TestSmall(t *testing.T) {
	check(t, "ParallelSum(nil)", ParallelSum(nil), 0)
	check(t, "ParallelSum([7])", ParallelSum([]int{7}), 7)
}

// As duas metades são somadas ao mesmo tempo
func TestAtTheSameTime(t *testing.T) {
	original := sum
	t.Cleanup(func() { sum = original })
	started := make(chan []int, 2)
	release := make(chan struct{})
	sum = func(v []int) int {
		select {
		case started <- v:
		default:
		}
		<-release
		return original(v)
	}

	total := make(chan int, 1)
	go func() { total <- ParallelSum([]int{1, 2, 3, 4, 5, 6}) }()

	var halves [][]int
	deadline := time.After(time.Second)
wait:
	for len(halves) < 2 {
		select {
		case h := <-started:
			halves = append(halves, h)
		case <-deadline:
			break wait
		}
	}
	close(release)

	check(t, "chamadas de somar rodando juntas", len(halves), 2)
	if len(halves) == 2 {
		check(t, "tamanho de cada metade", []int{len(halves[0]), len(halves[1])}, []int{3, 3})
	}
	check(t, "ParallelSum([1 2 3 4 5 6])", <-total, 21)
}
