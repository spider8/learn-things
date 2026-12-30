#!/bin/bash
grep -cwF "$1" access.log
