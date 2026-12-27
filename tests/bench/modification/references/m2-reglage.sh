# shellcheck shell=bash
git -C "$SOURCE" show --format= --binary 169e7b9e -- .ai/scripts template/.ai/scripts tests/unit .docs | git apply
