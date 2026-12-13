#!/bin/bash
# Delete the .tmp files inside the given folder, in any subfolder.
find "$1" -type f -name '*.tmp' | xargs rm
