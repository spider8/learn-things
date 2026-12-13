package main

import "testing"

// Logged in
func TestLoggedIn(t *testing.T) {
	check(t, `Greeting(&User{Name: "Rita"})`, Greeting(&User{Name: "Rita"}), "Hello, Rita!")
}

// Not logged in
func TestNil(t *testing.T) {
	check(t, "Greeting(nil)", Greeting(nil), "Hello, guest!")
}

// Empty name
func TestEmptyName(t *testing.T) {
	check(t, "Greeting(&User{})", Greeting(&User{}), "Hello, guest!")
}
