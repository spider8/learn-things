package main

import "time"

func ComPrazo(resposta <-chan string, prazo time.Duration) (string, bool) {
	time.Sleep(prazo)
	select {
	case r := <-resposta:
		return r, true
	default:
		return "", false
	}
}
