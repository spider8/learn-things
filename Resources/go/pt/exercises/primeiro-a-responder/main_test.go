package main

import (
	"testing"
	"time"
)

func depoisDe(atraso time.Duration, texto string) <-chan string {
	c := make(chan string, 1)
	go func() {
		time.Sleep(atraso)
		c <- texto
	}()
	return c
}

// A resposta chega antes do prazo
func TestATempo(t *testing.T) {
	inicio := time.Now()
	r, ok := ComPrazo(depoisDe(10*time.Millisecond, "pronto"), 500*time.Millisecond)
	confira(t, "a resposta", r, "pronto")
	confira(t, "chegou a tempo", ok, true)
	confira(t, "voltou sem esperar o prazo inteiro", time.Since(inicio) < 250*time.Millisecond, true)
}

// O prazo acaba antes
func TestAtrasada(t *testing.T) {
	r, ok := ComPrazo(depoisDe(time.Second, "tarde demais"), 20*time.Millisecond)
	confira(t, "a resposta", r, "")
	confira(t, "chegou a tempo", ok, false)
}

// Um canal que nunca responde
func TestNunca(t *testing.T) {
	_, ok := ComPrazo(make(chan string), 20*time.Millisecond)
	confira(t, "chegou a tempo", ok, false)
}
