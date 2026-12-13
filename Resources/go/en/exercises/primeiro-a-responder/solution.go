package main

import "time"

// WithTimeout waits for the answer for at most timeout.
func WithTimeout(reply <-chan string, timeout time.Duration) (string, bool) {
	select {
	case r := <-reply:
		return r, true
	case <-time.After(timeout):
		return "", false
	}
}
