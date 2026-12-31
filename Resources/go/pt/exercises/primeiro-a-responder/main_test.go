package main

import (
	"testing"
	"time"
)

func after(delay time.Duration, text string) <-chan string {
	c := make(chan string, 1)
	go func() {
		time.Sleep(delay)
		c <- text
	}()
	return c
}

// A resposta chega antes do prazo
func TestInTime(t *testing.T) {
	start := time.Now()
	r, ok := WithTimeout(after(10*time.Millisecond, "pronto"), 500*time.Millisecond)
	check(t, "a resposta", r, "pronto")
	check(t, "chegou a tempo", ok, true)
	check(t, "voltou sem esperar o prazo inteiro", time.Since(start) < 250*time.Millisecond, true)
}

// O prazo acaba antes
func TestLate(t *testing.T) {
	r, ok := WithTimeout(after(time.Second, "tarde demais"), 20*time.Millisecond)
	check(t, "a resposta", r, "")
	check(t, "chegou a tempo", ok, false)
}

// Um canal que nunca responde
func TestNever(t *testing.T) {
	_, ok := WithTimeout(make(chan string), 20*time.Millisecond)
	check(t, "chegou a tempo", ok, false)
}
