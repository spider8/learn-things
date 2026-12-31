package main

import "time"

// WithTimeout espera a resposta por no máximo prazo.
func WithTimeout(reply <-chan string, timeout time.Duration) (string, bool) {
	select {
	case r := <-reply:
		return r, true
	case <-time.After(timeout):
		return "", false
	}
}
