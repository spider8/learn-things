package main

import "time"

func WithTimeout(reply <-chan string, timeout time.Duration) (string, bool) {
	time.Sleep(timeout)
	select {
	case r := <-reply:
		return r, true
	default:
		return "", false
	}
}
