#!/bin/bash
find "$1" -type f -name '*.tmp' | xargs -I {} rm {}
