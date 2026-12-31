package main

import "time"

// Com default no lugar do prazo, desiste na hora se a resposta ainda não chegou.
func WithTimeout(reply <-chan string, timeout time.Duration) (string, bool) {
	select {
	case r := <-reply:
		return r, true
	default:
		return "", false
	}
}
