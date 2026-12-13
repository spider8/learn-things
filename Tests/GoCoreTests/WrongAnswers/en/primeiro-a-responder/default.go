package main

import "time"

// With default instead of the deadline, it gives up at once if the answer hasn't arrived yet.
func WithTimeout(reply <-chan string, timeout time.Duration) (string, bool) {
	select {
	case r := <-reply:
		return r, true
	default:
		return "", false
	}
}
