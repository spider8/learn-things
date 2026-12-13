package main

import (
	"errors"
	"fmt"
	"testing"
)

// The bare error
func TestBare(t *testing.T) {
	check(t, "CanRetry(ErrOutOfStock)", CanRetry(ErrOutOfStock), true)
}

// The error wrapped with the order number
func TestWrapped(t *testing.T) {
	err := fmt.Errorf("order 12: %w", ErrOutOfStock)
	check(t, `CanRetry("order 12: out of stock")`, CanRetry(err), true)
}

// Wrapped twice
func TestTwoLayers(t *testing.T) {
	err := fmt.Errorf("checkout: %w", fmt.Errorf("order 12: %w", ErrOutOfStock))
	check(t, "CanRetry with two layers", CanRetry(err), true)
}

// Another error with the same message doesn't count
func TestOtherError(t *testing.T) {
	check(t, `CanRetry(errors.New("out of stock"))`, CanRetry(errors.New("out of stock")), false)
}

// No error, nothing to retry
func TestNil(t *testing.T) {
	check(t, "CanRetry(nil)", CanRetry(nil), false)
}
