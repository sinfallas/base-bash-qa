#!/usr/bin/env bash
# Deliberately invalid fixture for ShellCheck negative verification (must fail)
UNUSED_SECRET="demo"
echo $1
unknown_unquoted_var=$2
cat $unknown_unquoted_var
