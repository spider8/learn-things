package main

import "errors"

func Proteger(f func()) (err error) {
	defer func() {
		if texto, ok := recover().(string); ok {
			err = errors.New("pânico: " + texto)
		}
	}()
	f()
	return nil
}
