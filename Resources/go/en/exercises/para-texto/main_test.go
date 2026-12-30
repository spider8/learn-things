package main

import "testing"

// Integers and decimals
func TestNumbers(t *testing.T) {
	check(t, "ToText(42)", ToText(42), "42")
	check(t, "ToText(2.5)", ToText(2.5), "2.50")
}

// True and false become yes and no
func TestBooleans(t *testing.T) {
	check(t, "ToText(true)", ToText(true), "yes")
	check(t, "ToText(false)", ToText(false), "no")
}

// Text shows as it is
func TestText(t *testing.T) {
	check(t, `ToText("bread")`, ToText("bread"), "bread")
}

// An interface with nothing inside
func TestNil(t *testing.T) {
	check(t, "ToText(nil)", ToText(nil), "empty")
}

// Other types, including other integers
func TestOthers(t *testing.T) {
	check(t, "ToText(int64(7))", ToText(int64(7)), "?")
	check(t, "ToText('a')", ToText('a'), "?")
	check(t, "ToText(float32(2.5))", ToText(float32(2.5)), "?")
}
