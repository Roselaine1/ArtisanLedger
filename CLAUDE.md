# Notes for Claude (from Rose)

These apply to every chat that works on this repository.

- **Rose updates her addons with GitHub Desktop** (Fetch origin, then Pull origin, then `/reload` or a game restart). There is no automatic updater, and she doesn't want one.
- **Never add anything that runs on its own or runs downloaded code**: no scheduled tasks, no background updaters, no `Invoke-RestMethod`/`irm` piped into `scriptblock`/`iex`, no hidden PowerShell, no `-ExecutionPolicy Bypass` installers. On 2026-12-01 an hourly updater built that way was blocked by Windows Defender as a Trojan, and it was removed from all three repos (ArtisanLedger, StealthCombatUI, TidesAloft).
  - **One approved exception (Rose, 2026-12-11): PriceSync** (`tools/PriceSync/`). It starts with Windows from the Startup folder (installed by hand with `Install-PriceSync.cmd`, removed with `Uninstall-PriceSync.cmd`), runs minimized and visible in the taskbar, and every 10 minutes in game / hourly otherwise downloads Umbral Market's price JSON and writes it as data into `WebData.lua`. Keep it that way: data only, nothing downloaded is ever run (no `Invoke-Expression`/`iex`, no downloaded `.lua` copied in), no hidden window, no `-ExecutionPolicy Bypass`, no scheduled task. Anything else that runs on its own still needs Rose's explicit OK.
  - `WebData.lua` stays out of git (`.gitignore`): Umbral Market asks that its data not be republished, and wants "Data by Umbral Market" shown wherever its prices appear.
- **Keep the addon installable from a GitHub Desktop clone.** The addon files sit at the top of the repo, so it is cloned straight into `_forever_\Interface\AddOns\ArtisanLedger`.
- **Other chats push here too.** Fetch before you push, rebase your commits on top, and never force-push over someone else's work. The release workflow may add "Version x.y.z [skip ci]" commits after a push.
