package main

import (
	"errors"
	"fmt"
	"testing"
)

// Everything filled in
func TestRight(t *testing.T) {
	check(t, `SignUp("Ana", "ana@x.com") == nil`, SignUp("Ana", "ana@x.com") == nil, true)
}

// The message has the prefix and the field
func TestMessage(t *testing.T) {
	err := SignUp("", "ana@x.com")
	check(t, `the error of SignUp("", "ana@x.com") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), "sign-up: empty field: name")
	}
}

// The name comes before the email
func TestOrder(t *testing.T) {
	check(t, `the field of SignUp("", "")`, FailedField(SignUp("", "")), "name")
	check(t, `the field of SignUp("Ana", "")`, FailedField(SignUp("Ana", "")), "email")
}

// The FieldError is still inside the returned error
func TestWrapped(t *testing.T) {
	var field FieldError
	check(t, "errors.As finds the FieldError", errors.As(SignUp("Ana", ""), &field), true)
	check(t, "the field it found", field.Field, "email")
}

// FailedField looks through several layers
func TestLayers(t *testing.T) {
	err := fmt.Errorf("saving: %w", fmt.Errorf("checking: %w", FieldError{Field: "zip"}))
	check(t, "the field of an error wrapped twice", FailedField(err), "zip")
}

// The field comes from the FieldError, not from the text of the message
func TestMessageText(t *testing.T) {
	wrapped := fmt.Errorf("saving: %w (row 3 of the sheet)", FieldError{Field: "zip"})
	check(t, "the field of an error with text after the %w", FailedField(wrapped), "zip")
	same := errors.New("sign-up: empty field: name")
	check(t, "the field of an errors.New with the same text, which is not a FieldError", FailedField(same), "")
}

// Another error, and none
func TestOther(t *testing.T) {
	check(t, "the field of some other error", FailedField(errors.New("no network")), "")
	check(t, "the field of nil", FailedField(nil), "")
}

// The email's error carries the same prefix
func TestEmailMessage(t *testing.T) {
	err := SignUp("Ana", "")
	check(t, `the error of SignUp("Ana", "") exists`, err != nil, true)
	if err != nil {
		check(t, "the message", err.Error(), "sign-up: empty field: email")
	}
}
