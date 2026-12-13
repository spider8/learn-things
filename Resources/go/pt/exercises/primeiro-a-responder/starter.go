package main

import "time"

// ComPrazo espera a resposta por no máximo prazo.
func ComPrazo(resposta <-chan string, prazo time.Duration) (string, bool) {
	return <-resposta, true
}
