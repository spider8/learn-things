package main

import "errors"

func Protect(f func()) (err error) {
	defer func() {
		if text, ok := recover().(string); ok {
			err = errors.New("pânico: " + text)
		}
	}()
	f()
	return nil
}
