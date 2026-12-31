package main

import (
	"slices"
	"testing"
	"time"
)

func channelWith(values ...int) chan int {
	c := make(chan int, len(values))
	for _, v := range values {
		c <- v
	}
	return c
}

// read recebe um valor, ou diz o que aconteceu em vez disso.
func read(t *testing.T, c <-chan int) (int, bool) {
	t.Helper()
	select {
	case v, ok := <-c:
		return v, ok
	case <-time.After(500 * time.Millisecond):
		t.Fatal("nada chegou da saída em meio segundo")
		return 0, false
	}
}

// Tudo o que entra sai, e a saída fecha
func TestEverything(t *testing.T) {
	a, b := channelWith(1, 2, 3), channelWith(10, 20)
	close(a)
	close(b)
	out := Merge(a, b)
	var got []int
	for {
		v, ok := read(t, out)
		if !ok {
			break
		}
		got = append(got, v)
	}
	slices.Sort(got)
	check(t, "os valores, em ordem crescente", got, []int{1, 2, 3, 10, 20})
}

// Um canal calado não segura o outro
func TestSilent(t *testing.T) {
	silent := make(chan int)
	out := Merge(silent, channelWith(7))
	v, ok := read(t, out)
	check(t, "o valor de b, com a calado", v, 7)
	check(t, "a saída continua aberta", ok, true)

	out = Merge(channelWith(8), silent)
	v, _ = read(t, out)
	check(t, "o valor de a, com b calado", v, 8)
}

// Um fecha antes, e o outro continua
func TestOneClosesFirst(t *testing.T) {
	a, b := make(chan int), make(chan int)
	out := Merge(a, b)
	close(a)
	select {
	case v, ok := <-out:
		if ok {
			t.Fatalf("a fechou vazio, e a saída entregou %d", v)
		}
		t.Fatal("a saída fechou com b ainda aberto")
	case <-time.After(50 * time.Millisecond):
	}
	go func() { b <- 5; close(b) }()
	v, _ := read(t, out)
	check(t, "o valor de b depois do fim de a", v, 5)
	_, ok := read(t, out)
	check(t, "a saída aberta depois do fim dos dois", ok, false)
}

// O mesmo, com b fechando antes de a
func TestTheOtherClosesFirst(t *testing.T) {
	a, b := make(chan int), make(chan int)
	out := Merge(a, b)
	close(b)
	select {
	case v, ok := <-out:
		if ok {
			t.Fatalf("b fechou vazio, e a saída entregou %d", v)
		}
		t.Fatal("a saída fechou com a ainda aberto")
	case <-time.After(50 * time.Millisecond):
	}
	go func() { a <- 6; close(a) }()
	v, _ := read(t, out)
	check(t, "o valor de a depois do fim de b", v, 6)
	_, ok := read(t, out)
	check(t, "a saída aberta depois do fim dos dois", ok, false)
}
