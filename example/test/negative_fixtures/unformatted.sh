#!/usr/bin/env bash
# Deliberately unformatted fixture for shfmt negative verification (must fail)
if [ "${1:-}" = "ok" ]; then
echo "bad indent"
    echo "worse indent"
fi
