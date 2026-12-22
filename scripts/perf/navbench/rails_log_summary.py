#!/usr/bin/env python3
"""Per-endpoint server timings from a Rails production log (#341, see README.md).

Reads the log on stdin, pairs each request's Started and Completed lines by request id, and prints per endpoint:
requests, p50/max total ms, p50 Views ms, p50 ActiveRecord ms, and p50/max SQL queries. Numeric path segments become
:id and query strings are ignored. Only /api/ requests are listed unless --all is given.

    scripts/perf/navbench/compose.sh logs --no-log-prefix --since 10m rails | scripts/perf/navbench/rails_log_summary.py
"""
import argparse
import re
import statistics
import sys

REQUEST_ID = re.compile(r'INFO -- : \[([0-9a-f-]{36})\] ')
STARTED = re.compile(r'Started (GET|POST|PUT|PATCH|DELETE) "([^"?]+)')
COMPLETED = re.compile(r'Completed (\d{3}) .*? in (\d+)ms')
VIEWS = re.compile(r'Views: ([\d.]+)ms')
ACTIVE_RECORD = re.compile(r'ActiveRecord: ([\d.]+)ms')
QUERIES = re.compile(r'\((\d+) queries, \d+ cached\)')


def number(pattern, line, cast=float):
    match = pattern.search(line)
    return cast(match.group(1)) if match else 0


def endpoints(lines):
    pending, rows = {}, {}
    for line in lines:
        request = REQUEST_ID.search(line)
        if not request:
            continue
        started = STARTED.search(line)
        if started:
            pending[request.group(1)] = f"{started.group(1)} {re.sub(r'/[0-9]+(?=/|$)', '/:id', started.group(2))}"
            continue
        completed = COMPLETED.search(line)
        if completed and request.group(1) in pending:
            rows.setdefault(pending.pop(request.group(1)), []).append({
                'status': completed.group(1),
                'total': int(completed.group(2)),
                'views': number(VIEWS, line),
                'active_record': number(ACTIVE_RECORD, line),
                'queries': number(QUERIES, line, int),
            })
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n', 1)[0])
    parser.add_argument('--all', action='store_true', help='also list requests outside /api/')
    args = parser.parse_args()
    rows = {endpoint: values for endpoint, values in endpoints(sys.stdin).items() if args.all or '/api/' in endpoint}
    print(f"{'endpoint':72} {'n':>4} {'p50 ms':>7} {'max ms':>7} {'views':>7} {'AR':>7} {'queries':>8} {'max q':>6}  status")
    for endpoint, values in sorted(rows.items(), key=lambda item: -statistics.median(v['total'] for v in item[1])):
        def p50(key):
            return statistics.median(value[key] for value in values)
        statuses = ','.join(sorted({value['status'] for value in values}))
        print(f"{endpoint[:72]:72} {len(values):4d} {p50('total'):7.0f} {max(v['total'] for v in values):7d} {p50('views'):7.1f} "
              f"{p50('active_record'):7.1f} {p50('queries'):8.0f} {max(v['queries'] for v in values):6d}  {statuses}")


if __name__ == '__main__':
    main()
