# JDownloader 2 Regrabber

Event Scripter action for **JDownloader 2**: right-click selected items in the **Downloads** tab to re-send their URLs into **Linkgrabber**, keeping package name and download folder. Optionally remove the old Download-list entries (files on disk are not deleted).

## Requirements

- JDownloader 2 (Windows)
- Event Scripter extension (installer enables it)
- PowerShell 5.1+

## Install

1. Quit JDownloader completely.
2. From this repo folder:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

If auto-detect fails:

```powershell
.\install.ps1 -JdHome "C:\path\to\JDownloader"
```

Or set `JD_HOME` to the install folder, then run `.\install.ps1`.

3. Start JDownloader 2.
4. **Downloads** → select link(s) → right-click → **Regrabber**.
5. Allow Event Scripter API prompts on first use.
6. Confirm packages in **Linkgrabber**.

### Installer options

| Flag | Effect |
|------|--------|
| `-JdHome <path>` | Force JD install directory |
| `-SkipMenu` | Install script only; do not patch context menu |

## Manual install

1. Enable **Event Scripter** under Settings → Extension modules.
2. Add script, trigger: **Downloadlist Contextmenu Button Pressed**.
3. Paste contents of `scripts/regrabber.js`.
4. Downloads context menu → Menu Manager → add **EventScripter Trigger** → rename exactly to `Regrabber`.

## Behavior

- Groups selection by package / folder.
- Calls `linkgrabberv2.addLinks` with `packageName`, `destinationFolder`, `overwritePackagizerRules: true`.
- If `REMOVE_OLD` is `true` in the script, asks before `downloadsV2.removeLinks`.
- Expired hoster links only recover if JD still has a usable content/plugin URL.

Toggle remove-old: edit `REMOVE_OLD` in `scripts/regrabber.js`, then re-run `install.ps1`.

## Notes

- Rhino (Event Scripter) does not allow top-level `return`.
- Installer writes backups next to JD config files (`*.bak-regrabber-*`).
- Not affiliated with Appwork / JDownloader.

## License

MIT
