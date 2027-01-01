#!/usr/bin/env python3
"""The tests to run once more: those whose only failure is that the test tool didn't notice that the app had closed.
Prints them for xcodebuild, one on a line. Prints nothing if anything else failed, for then nothing is repeated.
See docs/testing-strategy.md."""
import json
import re
import subprocess
import sys

summary = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", sys.argv[1]], capture_output=True, text=True, check=True).stdout
failures = json.loads(summary)["testFailures"]
if all(re.fullmatch(r"Failed to terminate com\.avgen\.app:\d+: Failed to terminate com\.avgen\.app:0", f["failureText"].strip()) for f in failures):
    for name in sorted({f"{f['targetName']}/{f['testIdentifierString'].removesuffix('()')}" for f in failures}):
        print(f"-only-testing:{name}")
