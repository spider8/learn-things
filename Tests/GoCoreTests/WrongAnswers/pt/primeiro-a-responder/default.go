package main

import "time"

// Com default no lugar do prazo, desiste na hora se a resposta ainda não chegou.
func ComPrazo(resposta <-chan string, prazo time.Duration) (string, bool) {
	select {
	case r := <-resposta:
		return r, true
	default:
		return "", false
	}
}
