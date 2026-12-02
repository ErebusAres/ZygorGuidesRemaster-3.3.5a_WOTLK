# Release checker

Use Git, PowerShell, and a `lua` executable on PATH, or pass its path as `-Lua`. From the repository root:

```powershell
./tools/release/check-release.ps1
```

For a version bump that has not been committed, pass `-Candidate` and list **all** intended changed, added, and removed repository paths with `-ExpectedChange`. The checker then expects the addon revision to be one greater than the current commit count. After committing, omit both flags.

```powershell
$files = 'README.md', 'ZygorGuidesViewerRM/Ver.lua', 'ZygorGuidesViewerRM/ZygorGuidesViewerRM.toc'
./tools/release/check-release.ps1 -Candidate -ExpectedChange $files -LiveRoot 'E:\WoW\_retail_\Interface\AddOns\ZygorGuidesViewerRM'
```

`-LiveRoot` checks the version files and any changed addon paths for byte-for-byte parity, then runs the same regressions on the live copy. It does not scan unrelated live files.

For Wrath compatibility, install `lupa` into a dedicated Python environment and pass that environment's Python executable using `-Lua51Python`. The checker verifies the Lua 5.1 runtime and runs the same syntax and regression checks there as well. It reports when live or Lua 5.1 checks are skipped. The checker does not install packages, fetch, stage, commit, push, or modify the addon.

If you installed `lupa` with `pip --target`, pass the target directory as `-Lua51ModulePath` as well.
