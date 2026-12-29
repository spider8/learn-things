package main

import "fmt"

// Protect runs f and turns a panic from it into an error.
func Protect(f func()) (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("panic: %v", r)
		}
	}()
	f()
	return nil
}
