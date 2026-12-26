# Zygor Guides Viewer Remaster 3.1.262 — Wrath 3.3.5a

Install the packaged ZIP using the instructions below. The repository is source code.
Only the generated AddOns tree is modular. The ordinary source folder by itself is not this package.
## How modules work
## How the candidate works

The original folder owns the saved variables, bindings, artwork, and a small loader. /zgmodules selects features and seven guide packs. The status column describes the current session; checkbox edits are staged until Apply and reload. Applying is blocked in combat. Master off plus reload prevents every feature load. Disabling the core in the character screen prevents its dependents from starting. Reload is necessary to reclaim memory. Nothing runs a periodic collector.

The shared Runtime folder loads once if any feature is available. It still contains shared viewer code, frame definitions, quest/NPC dictionaries, map helpers and the widget layer, so Gear-only is NOT a completely stripped standalone viewer-free runtime. Guide event registration, the quest tracker and visible viewer startup are gated. The other five feature folders are requested only if enabled. Guide catalogs keep original Lua conditions, headers and shared includes; step text loads by pack on resolution. Existing default-guide chain indexing can load Leveling when restoring a guide. ItemScore uses numeric lookups, not pairs() across the whole export. Enumerating that table now sees only resident ranges. Actual gear scans can load many ranges; worst-case memory can approach the original. Travel and Gold controls in the legacy UI are not a replacement for the central module switches.

## Rebuild and verify

Use Node 24, Lua 5.4, and the project's Python + Lupa Lua 5.1 runner. From the worktree root:

1. Preserve the old candidate directory elsewhere. The builder refuses to overwrite a tree.
2. Run `node tools/modules/build.mjs` then `node tools/modules/build.mjs --verify`. Verification regenerates the expected manifest in memory, checks dependencies and XML references, and rejects added, changed or missing files.
3. Run `tools/release/check-release.ps1 -Modules -ExpectedChange $reviewedPaths -Lua51Python $python -Lua51ModulePath $lupa`. Use a separately reviewed list of candidate changes, not live-folder mode. For a targeted check, run `lua tools/modules/verify.lua ZygorGuidesViewerRM`.
4. The archive contains 28 sibling addon folders under AddOns, this file and LICENSE. Do not deploy from source or mix old folders with the release.

## Offline measurements (December 25, 2026)

The fixture models loader decisions and runs actual catalog and item data, not the whole WoW runtime. On Lua 5.1 the original item table alone retained about 28,239 KiB after collection. Loading an additional eager catalog beside the modular build used about 9,079 KiB Alliance / 6,418 KiB Horde. These figures are not additive client savings. All 25,525 distinct original item rows and all resolved body strings matched both faction runs (1,621 Alliance / 1,376 Horde). The export's header understates its size. Original duplicate row order is retained for 33425, 33375 and 1746.

With Lua 5.4 GC suspended only in an offline fixture, 60 warmed scans of 20 quests with two static objectives each allocated 996.3 KiB before and 6.8 KiB after. A same-time burst of 100 updates before guide readiness scanned 100 times before and once after. No claim is made about the reported 86.15 MB or +272.3 KB/s raid observation.

## Install, upgrade and rollback

1. Quit WoW completely. Back up WTF and move the old ZygorGuidesViewerRM folder and any previous ZygorGuidesViewerRM_* modules outside AddOns. Keep your custom guides and talent builds.
2. Use the packaged ZIP, not GitHub's source download. Copy all 28 folders inside the ZIP's AddOns directory directly into Interface/AddOns. Check for both ZygorGuidesViewerRM/ZygorGuidesViewerRM.toc and ZygorGuidesViewerRM_Gear/ZygorGuidesViewerRM_Gear.toc at that level. Do not nest AddOns twice or merge different versions.
3. Restore only your own Guide01–40 files in ZygorGuidesViewerRM_Guides/Guides and build01–10 files in ZygorGuidesViewerRM_Talents/ZygorTalentAdvisor/Builds. Keep the new TOCs and loaders. The core still owns the original viewer and talent settings; module preferences use ZygorRMSettings.
4. Enable the core and desired modules at character selection. Use /zgmodules in game. A checked pack under a disabled parent stays inactive. Pending changes take effect only after Apply and reload, outside combat. Closing without applying discards edits. An enabled pack can stay unloaded until needed.
5. To roll back, quit, move all 28 module folders out of AddOns and restore the previous folders and matching saved settings from the same backup. Restoring the entire WTF snapshot also reverts unrelated settings made since that backup.

## Native validation

Isolated smoke tests covered feature startup, master off, saved-guide restore, dungeon loading, pending settings and crafting with and without the viewer. Full raid, combat, travel and auction refresh testing remains outstanding.

Match character, location, other addons, client, elapsed time and saved state. Compare original to master-off, core-only, each single feature, and all enabled with no guide, saved guide, and a populated gear scan. After each reload and warmup, use /zgmemory gc once outside combat, then /zgmemory at 60 and 120 seconds for aggregate net growth across all matching folders. Sample /zgmemory gc again for retained memory. Net growth is not gross allocation traffic. For the original use the same client memory API on the original folder alone.

Verify Ace initialization and startup exactly once, no blocked parent/pack loads, locale, guide browser, saved step and progress, realm filters, navigation, dungeon links with/without Guides, delayed quest data, gold routes, AH, talent builds, gear scoring and combat deferral. Verify no stale buttons or timers after reload, native disabled dependencies, and upgrade/rollback. Offline fixtures do not validate real frame creation, combat lockdown, or client memory attribution.
