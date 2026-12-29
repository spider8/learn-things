package main

import (
	"errors"
	"strconv"
	"testing"
)

// A valid port
func TestValid(t *testing.T) {
	n, err := ReadPort("8080")
	check(t, `the port from ReadPort("8080")`, n, 8080)
	check(t, `the error of ReadPort("8080") is nil`, err == nil, true)
}

// Text that isn't a number: the message has the prefix
func TestMessage(t *testing.T) {
	_, err := ReadPort("http")
	check(t, `the error of ReadPort("http") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), `port: strconv.Atoi: parsing "http": invalid syntax`)
	}
}

// The error from Atoi is still inside
func TestWrapped(t *testing.T) {
	_, err := ReadPort("http")
	check(t, `errors.Is(err, strconv.ErrSyntax)`, errors.Is(err, strconv.ErrSyntax), true)
}

// Outside 1 to 65535
func TestOutOfRange(t *testing.T) {
	_, err := ReadPort("70000")
	check(t, `errors.Is(err, ErrOutOfRange) for "70000"`, errors.Is(err, ErrOutOfRange), true)
	_, err = ReadPort("0")
	check(t, `errors.Is(err, ErrOutOfRange) for "0"`, errors.Is(err, ErrOutOfRange), true)
	_, err = ReadPort("-1")
	check(t, `errors.Is(err, ErrOutOfRange) for "-1"`, errors.Is(err, ErrOutOfRange), true)
	_, err = ReadPort("65536")
	check(t, `errors.Is(err, ErrOutOfRange) for "65536"`, errors.Is(err, ErrOutOfRange), true)
}

// The edges are valid
func TestEdges(t *testing.T) {
	n, err := ReadPort("1")
	check(t, `ReadPort("1")`, n, 1)
	check(t, `the error of ReadPort("1") is nil`, err == nil, true)
	n, err = ReadPort("65535")
	check(t, `ReadPort("65535")`, n, 65535)
	check(t, `the error of ReadPort("65535") is nil`, err == nil, true)
}

// A number that doesn't even fit in an int
func TestHuge(t *testing.T) {
	_, err := ReadPort("99999999999999999999")
	check(t, `errors.Is(err, strconv.ErrRange) for "99999999999999999999"`, errors.Is(err, strconv.ErrRange), true)
}
