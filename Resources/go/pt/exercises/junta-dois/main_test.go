package main

import (
	"slices"
	"testing"
	"time"
)

func canalCom(valores ...int) chan int {
	c := make(chan int, len(valores))
	for _, v := range valores {
		c <- v
	}
	return c
}

// le recebe um valor, ou diz o que aconteceu em vez disso.
func le(t *testing.T, c <-chan int) (int, bool) {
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
func TestTudo(t *testing.T) {
	a, b := canalCom(1, 2, 3), canalCom(10, 20)
	close(a)
	close(b)
	saida := Juntar(a, b)
	var obtido []int
	for {
		v, ok := le(t, saida)
		if !ok {
			break
		}
		obtido = append(obtido, v)
	}
	slices.Sort(obtido)
	confira(t, "os valores, em ordem crescente", obtido, []int{1, 2, 3, 10, 20})
}

// Um canal calado não segura o outro
func TestCalado(t *testing.T) {
	calado := make(chan int)
	saida := Juntar(calado, canalCom(7))
	v, ok := le(t, saida)
	confira(t, "o valor de b, com a calado", v, 7)
	confira(t, "a saída continua aberta", ok, true)

	saida = Juntar(canalCom(8), calado)
	v, _ = le(t, saida)
	confira(t, "o valor de a, com b calado", v, 8)
}

// Um fecha antes, e o outro continua
func TestUmFechaAntes(t *testing.T) {
	a, b := make(chan int), make(chan int)
	saida := Juntar(a, b)
	close(a)
	select {
	case v, ok := <-saida:
		if ok {
			t.Fatalf("a fechou vazio, e a saída entregou %d", v)
		}
		t.Fatal("a saída fechou com b ainda aberto")
	case <-time.After(50 * time.Millisecond):
	}
	go func() { b <- 5; close(b) }()
	v, _ := le(t, saida)
	confira(t, "o valor de b depois do fim de a", v, 5)
	_, ok := le(t, saida)
	confira(t, "a saída aberta depois do fim dos dois", ok, false)
}

// O mesmo, com b fechando antes de a
func TestOutroFechaAntes(t *testing.T) {
	a, b := make(chan int), make(chan int)
	saida := Juntar(a, b)
	close(b)
	select {
	case v, ok := <-saida:
		if ok {
			t.Fatalf("b fechou vazio, e a saída entregou %d", v)
		}
		t.Fatal("a saída fechou com a ainda aberto")
	case <-time.After(50 * time.Millisecond):
	}
	go func() { a <- 6; close(a) }()
	v, _ := le(t, saida)
	confira(t, "o valor de a depois do fim de b", v, 6)
	_, ok := le(t, saida)
	confira(t, "a saída aberta depois do fim dos dois", ok, false)
}
