package main

import "errors"

// ErrOutOfStock is the failure of an order that can be retried later.
var ErrOutOfStock = errors.New("out of stock")

// CanRetry says whether the failure was a lack of stock, even when wrapped.
func CanRetry(err error) bool {
	return errors.Is(err, ErrOutOfStock)
}
