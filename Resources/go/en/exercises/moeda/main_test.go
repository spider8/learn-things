package main

import (
	"fmt"
	"testing"
)

// Dollars and cents
func TestCommon(t *testing.T) {
	check(t, "Cents(1234).String()", Cents(1234).String(), "$12.34")
}

// Single-digit cents get a zero
func TestLeadingZero(t *testing.T) {
	check(t, "Cents(705).String()", Cents(705).String(), "$7.05")
}

// Less than a dollar
func TestOnlyCents(t *testing.T) {
	check(t, "Cents(9).String()", Cents(9).String(), "$0.09")
}

// Round amounts
func TestRound(t *testing.T) {
	check(t, "Cents(150000).String()", Cents(150000).String(), "$1500.00")
}

// fmt uses the String method on its own
func TestInPrintln(t *testing.T) {
	check(t, "fmt.Sprint(Cents(250))", fmt.Sprint(Cents(250)), "$2.50")
	check(t, `fmt.Sprintf("total: %v", Cents(1999))`, fmt.Sprintf("total: %v", Cents(1999)), "total: $19.99")
}
