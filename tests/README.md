# tests/

Automated `bats` regression suite for `dr` scripts and Zsh files.

Run all tests:

```bash
bats tests/
```

All tests run against an isolated temporary `$HOME` (`$BATS_TEST_TMPDIR/home`) and never modify your real home directory or `/etc/hosts`.
