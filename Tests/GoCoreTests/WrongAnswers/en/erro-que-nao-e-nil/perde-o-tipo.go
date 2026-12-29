package main

import "errors"

// PasswordError says why a password was rejected.
type PasswordError struct {
	Reason string
}

func (e *PasswordError) Error() string {
	return "password rejected: " + e.Reason
}

func validate(password string) *PasswordError {
	if len(password) < 8 {
		return &PasswordError{Reason: "too short"}
	}
	return nil
}

// LogIn returns an error only when the password is rejected.
func LogIn(password string) error {
	if e := validate(password); e != nil {
		return errors.New(e.Error())
	}
	return nil
}
