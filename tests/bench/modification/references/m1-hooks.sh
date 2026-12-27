# shellcheck shell=bash
git -C "$SOURCE" show --format= --binary 13be5d11 -- .ai/scripts template/.ai/scripts tests/unit .docs | git apply
