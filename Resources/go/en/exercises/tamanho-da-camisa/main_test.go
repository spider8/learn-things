package main

import "testing"

// The sizes as they come
func TestExact(t *testing.T) {
	for text, want := range map[string]Size{"S": S, "M": M, "L": L, "XL": XL} {
		got, err := ParseSize(text)
		check(t, "ParseSize(\""+text+"\")", got, want)
		check(t, "the error of ParseSize(\""+text+"\") is nil", err == nil, true)
	}
}

// Lowercase and spaces
func TestNormalizes(t *testing.T) {
	got, err := ParseSize("  xl ")
	check(t, `ParseSize("  xl ")`, got, XL)
	check(t, `the error of ParseSize("  xl ") is nil`, err == nil, true)
}

// A size that doesn't exist
func TestUnknown(t *testing.T) {
	got, err := ParseSize("XXL")
	check(t, `ParseSize("XXL")`, got, Undefined)
	check(t, `the error of ParseSize("XXL") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), `unknown size: "XXL"`)
	}
}

// The message carries the text as it came
func TestOriginalMessage(t *testing.T) {
	_, err := ParseSize(" xxl ")
	check(t, `the error of ParseSize(" xxl ") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), `unknown size: " xxl "`)
	}
}

// Empty text
func TestEmpty(t *testing.T) {
	_, err := ParseSize("")
	check(t, `the error of ParseSize("") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), `unknown size: ""`)
	}
}

// A space in the middle is not a space at the ends
func TestSpaceInTheMiddle(t *testing.T) {
	got, err := ParseSize("X L")
	check(t, `ParseSize("X L")`, got, Undefined)
	check(t, `the error of ParseSize("X L") exists`, err != nil, true)
}
