package main

import (
	"context"
	"runtime"
	"testing"
	"time"
)

// A resposta chega antes de qualquer cancelamento
func TestAnswer(t *testing.T) {
	r, err := Query(context.Background(), func() string { return "achei" })
	check(t, "a resposta", r, "achei")
	check(t, "o erro", err, nil)
}

// O prazo vence no meio, e a função volta logo
func TestDeadline(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Millisecond)
	defer cancel()
	start := time.Now()
	r, err := Query(ctx, func() string { time.Sleep(time.Second); return "tarde" })
	check(t, "a resposta", r, "")
	check(t, "o erro", err, context.DeadlineExceeded)
	check(t, "voltou logo depois do prazo", time.Since(start) < 500*time.Millisecond, true)
}

// Alguém cancela à mão
func TestCanceled(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	release := make(chan struct{})
	defer close(release)
	time.AfterFunc(10*time.Millisecond, cancel)
	_, err := Query(ctx, func() string { <-release; return "tarde" })
	check(t, "o erro", err, context.Canceled)
}

// Nenhuma goroutine fica presa depois da desistência
func TestNoLeak(t *testing.T) {
	before := runtime.NumGoroutine()
	release := make(chan struct{})
	for range 50 {
		ctx, cancel := context.WithCancel(context.Background())
		cancel()
		Query(ctx, func() string { <-release; return "tarde" })
	}
	close(release)
	left := 0
	for range 100 {
		if left = runtime.NumGoroutine() - before; left <= 0 {
			break
		}
		time.Sleep(5 * time.Millisecond)
	}
	check(t, "goroutines presas depois de 50 desistências", max(left, 0), 0)
}
