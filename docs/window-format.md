# Timestamp format

logslice compares timestamps as plain strings. That keeps the script free of
date parsing, but it constrains the input.

## Accepted shape

    YYYY-MM-DDTHH:MM:SS

Zero padding is required. `--from` and `--to` are validated against this shape
and rejected with exit code 2 when they do not match.

## Why lexicographic order works

Fixed-width ISO 8601 stamps sort the same way as the moments they describe, so
`2024-05-01T12:30:00` is greater than `2024-05-01T08:00:00` under either
reading.

## What is not supported

- Offsets such as `+02:00`
- Fractional seconds
- Space separated dates
- Syslog style month names

Normalise those upstream, for example with `date -u +%Y-%m-%dT%H:%M:%S`.
