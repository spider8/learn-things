package main

import (
	"errors"
	"testing"
)

// A good password gets in
func TestGood(t *testing.T) {
	check(t, `LogIn("blue-pineapple") == nil`, LogIn("blue-pineapple") == nil, true)
}

// Eight characters are enough
func TestEight(t *testing.T) {
	check(t, `LogIn("12345678") == nil`, LogIn("12345678") == nil, true)
}

// A short password is rejected
func TestShort(t *testing.T) {
	err := LogIn("abc")
	check(t, `the error of LogIn("abc") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), "password rejected: too short")
	}
}

// The error is still a *PasswordError
func TestType(t *testing.T) {
	var rejected *PasswordError
	check(t, "errors.As finds the *PasswordError", errors.As(LogIn("abc"), &rejected), true)
}

// Seven characters are still too few
func TestSeven(t *testing.T) {
	check(t, `LogIn("1234567") == nil`, LogIn("1234567") == nil, false)
}
