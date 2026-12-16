# Idempotency tests

These tests verify the contract that every installer/entrypoint shares:

- running an install twice never fails,
- an already-installed tool causes no download, clone, or package-manager call,
- the empty stub files created by the old simulated handler are removed.

## Unix

```bash
bash tests/run-idempotency.sh
```

The test fakes installed executables in a temporary `HOME` and stubs `curl`
so any accidental network call becomes a hard failure.

## Windows

```powershell
.\tests\run-idempotency.ps1
```

It uses a temporary `HOME`, fake executables, and overrides `winget`,
`Invoke-RestMethod`, and `Invoke-WebRequest` to fail if called.

## Feature reconciliation (Unix)

    bash tests/run-feature-selection.sh
    python3 tests/test-setup-menu.py
    bash tests/run-reconciliation.sh
    bash tests/run-ide-cleanup.sh

The first two exercise saved choices and TUI cancellation. Reconciliation uses a mock package manager and temporary home; IDE cleanup uses real headless Neovim with temporary data and a stub Mason uninstaller. No real packages are removed.
