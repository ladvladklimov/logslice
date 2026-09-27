# logslice

logslice keeps the log lines that fall inside an ISO 8601 time window. It reads
one or more files, or stdin, compares the timestamp in a chosen whitespace
field, and writes the surviving lines unchanged.

## Quick start

    ./bin/logslice --from 2024-05-01T12:00:00 --to 2024-05-02T12:00:00 var/app.log

Timestamps are compared as strings, so every line needs the same
`YYYY-MM-DDTHH:MM:SS` shape. Mixed formats sort incorrectly.

## Options

| Flag | Argument | Default | Meaning |
| --- | --- | --- | --- |
| `--from` | timestamp | none | keep lines at or after this stamp |
| `--to` | timestamp | none | keep lines at or before this stamp |
| `--field` | integer | `1` | whitespace field holding the timestamp |
| `--grep` | regex | none | keep lines matching the pattern |
| `--invert` | none | off | invert the `--grep` decision |
| `--max` | integer | `0` | stop after N matches, `0` is unlimited |
| `--out` | path | stdout | write matches to a file |
| `--stats` | none | off | counters on stderr |
| `--config` | path | `config/logslice.json` | defaults file |

`--config` only accepts the `--config=path` form. Flags on the command line
win over values from the config file.

## Exit codes

| Code | Meaning |
| --- | --- |
| `0` | at least one line matched |
| `1` | the window matched nothing |
| `2` | bad flag, bad timestamp, or unreadable input |

## Sample run

    $ head -n 3 var/app.log
    2024-05-01T08:00:00 boot ok
    2024-05-01T12:30:00 cache warm
    2024-05-02T03:15:00 disk check

    $ ./bin/logslice --from 2024-05-01T12:00:00 --stats var/app.log
    2024-05-01T12:30:00 cache warm
    2024-05-02T03:15:00 disk check
    logslice: matched=2 total=3 bytes=62

## Configuration

`config/logslice.json` sets the starting `field` and `max_lines`. The shape is
described by `config/logslice.schema.json`, which any draft 2020-12 validator
can check.

## Tests

    ./tests/run_tests.sh

The harness writes fixtures into a temporary directory and exercises the
window, grep, limit, and exit code paths. Only bash and awk are required.
