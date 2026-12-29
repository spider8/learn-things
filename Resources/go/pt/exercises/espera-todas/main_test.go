package main

import (
	"runtime"
	"sync/atomic"
	"testing"
	"time"
)

// Uma lista comum
func TestComum(t *testing.T) {
	confira(t, "SomaDosQuadrados([1 2 3 4])", SomaDosQuadrados([]int{1, 2, 3, 4}), 30)
	confira(t, "SomaDosQuadrados(nil)", SomaDosQuadrados(nil), 0)
}

// Mil vezes seguidas, com uma vaga só para rodar
func TestSempre(t *testing.T) {
	t.Cleanup(func() { runtime.GOMAXPROCS(runtime.NumCPU()) })
	runtime.GOMAXPROCS(1)
	erradas := 0
	for range 1000 {
		if SomaDosQuadrados([]int{1, 2, 3}) != 14 {
			erradas++
		}
	}
	confira(t, "somas erradas em mil", erradas, 0)
}

// Espera o tempo que for preciso, com todas ao mesmo tempo
func TestTodasJuntas(t *testing.T) {
	original := quadrado
	t.Cleanup(func() { quadrado = original })
	var comecaram atomic.Int64
	todas := make(chan struct{})
	quadrado = func(n int) int {
		if comecaram.Add(1) == 5 {
			close(todas)
		}
		select {
		case <-todas:
		case <-time.After(200 * time.Millisecond):
		}
		time.Sleep(100 * time.Millisecond)
		return original(n)
	}
	inicio := time.Now()
	confira(t, "SomaDosQuadrados([1 2 3 4 5])", SomaDosQuadrados([]int{1, 2, 3, 4, 5}), 55)
	confira(t, "as cinco calcularam ao mesmo tempo", time.Since(inicio) < 450*time.Millisecond, true)
}
