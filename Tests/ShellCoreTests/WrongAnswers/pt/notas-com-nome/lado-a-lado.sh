#!/bin/bash
paste -d' ' <(sort averages.txt) <(sort names.txt)
