package main

import "errors"

func Protect(f func()) (err error) {
	defer func() {
		if text, ok := recover().(string); ok {
			err = errors.New("panic: " + text)
		}
	}()
	f()
	return nil
}
