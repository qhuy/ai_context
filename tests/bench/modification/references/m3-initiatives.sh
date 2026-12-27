# shellcheck shell=bash
git -C "$SOURCE" show --format= --binary f3536d58 -- .ai/scripts template/.ai/scripts tests/unit .docs | git apply
