#!/bin/bash
true | false | true
echo "${PIPESTATUS[*]}"
echo "${PIPESTATUS[*]}"
true | false | true
echo "$?"
