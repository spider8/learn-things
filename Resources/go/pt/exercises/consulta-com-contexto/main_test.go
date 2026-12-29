package main

import (
	"context"
	"runtime"
	"testing"
	"time"
)

// A resposta chega antes de qualquer cancelamento
func TestResposta(t *testing.T) {
	r, err := Consultar(context.Background(), func() string { return "achei" })
	confira(t, "a resposta", r, "achei")
	confira(t, "o erro", err, nil)
}

// O prazo vence no meio, e a função volta logo
func TestPrazo(t *testing.T) {
	ctx, cancelar := context.WithTimeout(context.Background(), 20*time.Millisecond)
	defer cancelar()
	inicio := time.Now()
	r, err := Consultar(ctx, func() string { time.Sleep(time.Second); return "tarde" })
	confira(t, "a resposta", r, "")
	confira(t, "o erro", err, context.DeadlineExceeded)
	confira(t, "voltou logo depois do prazo", time.Since(inicio) < 500*time.Millisecond, true)
}

// Alguém cancela à mão
func TestCancelada(t *testing.T) {
	ctx, cancelar := context.WithCancel(context.Background())
	liberar := make(chan struct{})
	defer close(liberar)
	time.AfterFunc(10*time.Millisecond, cancelar)
	_, err := Consultar(ctx, func() string { <-liberar; return "tarde" })
	confira(t, "o erro", err, context.Canceled)
}

// Nenhuma goroutine fica presa depois da desistência
func TestSemVazamento(t *testing.T) {
	antes := runtime.NumGoroutine()
	liberar := make(chan struct{})
	for range 50 {
		ctx, cancelar := context.WithCancel(context.Background())
		cancelar()
		Consultar(ctx, func() string { <-liberar; return "tarde" })
	}
	close(liberar)
	sobraram := 0
	for range 100 {
		if sobraram = runtime.NumGoroutine() - antes; sobraram <= 0 {
			break
		}
		time.Sleep(5 * time.Millisecond)
	}
	confira(t, "goroutines presas depois de 50 desistências", max(sobraram, 0), 0)
}
