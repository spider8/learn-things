package main

import "time"

// ComPrazo espera a resposta por no máximo prazo.
func ComPrazo(resposta <-chan string, prazo time.Duration) (string, bool) {
	select {
	case r := <-resposta:
		return r, true
	case <-time.After(prazo):
		return "", false
	}
}
