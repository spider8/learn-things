#!/bin/bash
# Print the extension of each input path, one per line.
rev | cut -d. -f1 | rev
