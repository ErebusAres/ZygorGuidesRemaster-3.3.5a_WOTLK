# Zygor Guides Viewer Remaster

Remastered Zygor Guides Viewer for **World of Warcraft: Wrath of the Lich King (WotLK) 3.3.5a (build 12340)**.

A remastered version of the classic Zygor Guides Viewer, updated for WotLK 3.3.5a private servers with a cleaner UI and maintained compatibility.

This project keeps the classic Zygor workflow while delivering a cleaner remastered presentation and active upkeep for the 3.3.5a community.

[![Download](https://img.shields.io/badge/Download-Addon-2ea043?style=for-the-badge&labelColor=555555)](https://github.com/ErebusAres/ZygorGuidesRemaster-3.3.5a_WOTLK/releases/download/v3.1.268/ZygorGuidesViewerRM-3.1.268.zip)
[![Install](https://img.shields.io/badge/Install-Quickly-8250df?style=for-the-badge&labelColor=555555)](#quick-install)
[![Help](https://img.shields.io/badge/Help-Localize-f0883e?style=for-the-badge&labelColor=555555)](#support-wanted-localization-qa)

![Guides Included](https://img.shields.io/badge/Guides-Included-orange) ![Last Commit](https://img.shields.io/github/last-commit/ErebusAres/ZygorGuidesRemaster-3.3.5a_WOTLK?label=Updated&color=brightgreen) ![WoW Compatible](https://img.shields.io/badge/For-WoW-yellow) ![Era WotLK 3.3.5a](https://img.shields.io/badge/Era-WotLK_3.3.5a-blue)

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/T6T01U9GMM)

## Version

- Version: **3.1.268**
- Intended client: **WotLK 3.3.5a / 12340**

> **New in 3.1: choose what loads.** Keep the full guide experience, run Gear Finder or Talent Advisor on its own, or turn everything off when you do not need Zygor. The addon now has a central module manager, load-on-demand guide packs, and lazy item database ranges. One ZIP installs the entire suite.

[Modular controls](#new-in-31-modular-loading) · [Memory tests](#measured-memory-usage) · [Quick install](#quick-install) · [Upgrade / rollback](#update-notes) · [Release notes](https://github.com/ErebusAres/ZygorGuidesRemaster-3.3.5a_WOTLK/releases/tag/v3.1.268)

## Who This Is For

This addon is intended for:

- World of Warcraft **WotLK 3.3.5a (build 12340)** clients
- Private server environments (for example TrinityCore-based servers)
- Players who want the classic Zygor guide experience with a cleaner UI

This project is primarily focused on **WotLK 3.3.5a**. Other clients may work, but support and testing are centered on 3.3.5a.

## What You Get

- Step-by-step leveling and quest progression guidance.
- Arrow and waypoint navigation while you play.
- Structured objective flow (accept, complete, and turn-in).
- A cleaner, more readable viewer UI designed for long play sessions.
- Gear Progression, ItemScore and Gear Finder for equipment upgrades.
- Talent Advisor and build recommendations.
- Gold and Auction House tools, crafting and guide-based gold routes.
- Independent feature switches and on-demand guide content.

## What Stayed the Same

Core 3.3.5a-era behavior is preserved:

- Guide parser and step engine.
- Map and waypoint workflow.
- Legacy guide execution patterns.
- Base `ZygorTalentAdvisor` behavior and structure.

## What's New in the Remaster

- Cleaner, retail-inspired UI shell for both guide browsing and options.
- New standalone Guide Manager (Home / Featured / Current / Recent) with category sidebar, search, favorites, and folder-style tree behavior.
- New in-app Options experience with categorized navigation, searchable pages, and improved layout consistency.
- Remastered waypoint arrow and objective text styling updates, including clearer action/title/distance presentation and distance color gradients.
- Accessibility improvements including colorblind presets and simplified noun-color handling for better readability.
- Ongoing compatibility focus for 3.3.5a environments and expanded guide coverage where applicable.

## New in 3.1: Modular Loading

Open **`/zgmodules`** in-game. Check the features you want, then select **Apply and reload UI to reclaim memory** outside combat. You can return to this panel even when the master switch is off.

| Feature | What it controls |
| --- | --- |
| **Enable Zygor** | Master switch for all optional features and data; the small configuration loader remains accessible. |
| Guide Viewer | Step-by-step quest and guide UI, guide tracking and guide packs. |
| Gear Progression / ItemScore / Gear Finder | Item scoring, upgrade suggestions and Gear Finder; can run without the Guide Viewer. |
| Talent Builds | Talent Advisor and class build recommendations. |
| Gold / Auction House | Auction and crafting tools; guide-based farming/gathering and crafting guide links need the applicable guide functionality. |
| Travel / Waypoints | Arrow and travel routing functionality. |

Guide Viewer also lets you select seven separate content packs: Leveling; Dailies; Dungeons and gear; Events, collections and other guides; Gold routes; Professions; and Achievements. Guide body data loads as needed. Fourteen item database ranges likewise load when their data is requested.

<p align="center">
  <img src="docs/images/3.1.262-modules-all-enabled.png" alt="Zygor module manager with all features enabled, showing loaded and unloaded guide packs" width="460" />
  <img src="docs/images/3.1.262-modules-guide-only.png" alt="Zygor module manager running only Guide Viewer and guide packs" width="460" />
</p>

*Native 3.1 pre-release test screenshots; the final panel has an opaque background and explicit pending-change labels.*

**How to read the status column:**

- **Enabled / loaded:** available and loaded in the current session.
- **Enabled / not loaded:** available, but not yet needed this session.
- **Disabled:** the feature (or its parent) is off. A checked child under a disabled parent remains inactive.
- **Pending: on / off / parent off:** the change is staged until you apply and reload. Close without applying to discard staged edits.

Turning a feature off does not instantly unload code that is already in memory; the UI reload is what reclaims it. The master switch is useful when Zygor is not needed, such as during a raid. Leave the features you use enabled for regular play. The shared runtime loads whenever an optional feature needs it, and Gear Finder may load many database ranges during actual scans.

### Why are there 28 folders?

Wrath 3.3.5a registers separate addons through a matching folder and `.toc` file. Like DBM, this arrangement allows WoW itself to load optional modules only when requested. The suite consists of two core/runtime folders, five feature folders, seven guide-pack folders and fourteen item-data folders.

This is **one addon suite, one download, and one in-game configuration panel**, not 28 separate downloads. Keep the folders side by side in `Interface/AddOns`; the original core owns the existing saved settings. Extra TOCs nested inside a single folder do not provide independent load-on-demand addons in this client.

## Measured Memory Usage

The following are actual **native WoW 3.3.5a smoke-test measurements** from December 25, 2026, on an isolated test client in a stationary, non-combat session. Values are aggregate Zygor addon memory after garbage collection, not total WoW RAM. All rows use the modular candidate, with configurations applied through `/zgmodules` and a UI reload.

| Configuration | Resident memory | Loaded Zygor folders |
| --- | ---: | ---: |
| All features enabled | 53.78 MiB | 21 |
| Master switch off | **1.78 MiB** | 1 |
| Guide Viewer only | 18.13 MiB | 5 |
| Gear Progression only | 38.24 MiB | 15 |
| Talent Builds only | 6.69 MiB | 3 |
| Gold / Auction House only | 8.33 MiB | 3 |
| Travel / Waypoints only | 8.32 MiB | 3 |

Master-off reduced resident Zygor memory by about **52 MiB (97%)** compared with the all-enabled test configuration. The savings from selectively disabling other features depend on the guides, item searches, character and zone in use. An enabled module can load further data as you use it. These are not like-for-like measurements against an older release or an entire raid encounter.

<p align="center"><img src="docs/images/3.1.262-modules-master-disabled.png" alt="Master switch off; all optional modules disabled but configuration remains accessible" width="460" /></p>

**Try it yourself:** use `/zgmemory gc` outside combat for a post-collection baseline, then `/zgmemory` to see all resident Zygor folders and their combined usage. Compare the same location, character, active guide, settings, other addons and elapsed idle time; use another `/zgmemory gc` sample to distinguish retained memory from transient allocations. The independent profiler cross-check for Travel-only was approximately 8.32 MiB.

### Reliability and compatibility

- All 25 maintained automated regression checks passed with Lua 5.1 and Lua 5.4; the release archive's 830 packaged files and 28 addon folders were verified.
- Native smoke tests covered all five independent feature configurations, master off, saved-guide restoration, on-demand dungeon guide loading, the module panel, and Gold crafting guide actions with the viewer enabled and disabled. Gear Finder's tested crafted-item filters matched the original data in three offline scenarios.
- Full raid/combat, actual route traversal, auction refresh/scanning, and broader realm-specific compatibility still need gameplay testing. Please include your version, server/client, module configuration, relevant guide or item and reproducible steps when reporting an issue.

## Key Controls

- `/zgmodules` — choose optional features and guide packs; apply changes with a reload.
- `/zgmemory` — display aggregate Zygor memory and loaded folder count.
- `/zgmemory gc` — measure after garbage collection (outside combat).
- `/zgold` — open the Gold Advisor when Gold/Auction House is enabled.
- Minimap icon:
  - Left-click toggles the guide viewer.
  - Right-click opens the Guide Manager.
  - Shift + Right-click opens options.
- Viewer toolbar:
  - Guides left-click opens the legacy quick guide dropdown.
  - Guides right-click opens the Guide Manager.
  - Settings left-click opens quick settings.
  - Settings right-click opens Guide Manager options.
- Gear Advisor role shortcuts:
  - `/zygortank` or `/ztank` selects the class's tank profile for the active talent group.
  - `/zygordps` or `/zdps` selects a matching damage profile.
  - `/zygorheal` or `/zheal` selects a healing profile; `/zygorsupport`, `/zsupport`, `/zygorsup`, and `/zsup` use the same healing-role profile because WotLK has no separate support stat set.
  - `/zygorrole auto` or `/zrole auto` returns only the active talent group to automatic talent-tree detection.

## Quick Install

1. Close WoW. If upgrading, read [Update Notes](#update-notes) first. Extract the [3.1.268 release ZIP](https://github.com/ErebusAres/ZygorGuidesRemaster-3.3.5a_WOTLK/releases/download/v3.1.268/ZygorGuidesViewerRM-3.1.268.zip), not GitHub’s source archive.
2. Copy **all 28 folders** from the ZIP’s `AddOns` directory directly into `Interface\AddOns\`. Keep them side by side.
3. Confirm the TOC is at `Interface\AddOns\ZygorGuidesViewerRM\ZygorGuidesViewerRM.toc`. There should be no extra versioned or repository folder in that path.
4. Enable the core and desired modules at character selection. In-game, use `/zgmodules` to change settings. Apply and reload outside combat to reclaim memory.

```text
Interface/
└── AddOns/
    ├── ZygorGuidesViewerRM/
    │   └── ZygorGuidesViewerRM.toc
    ├── ZygorGuidesViewerRM_Runtime/
    ├── ZygorGuidesViewerRM_Guides/
    ├── ZygorGuidesViewerRM_Gear/
    ├── ZygorGuidesViewerRM_Talents/
    └── ... (all remaining folders from the ZIP)
```

## Common Issues

**Addon not showing in-game**

- Make sure the folder structure is:
  - `Interface\AddOns\ZygorGuidesViewerRM\ZygorGuidesViewerRM.toc`
- Do not nest folders (no double folder level).

**Out of date warning**

- Enable **Load out of date AddOns** on the character select screen.

**Guide not progressing**

- Some imported guides may not fully match 3.3.5a data.
- See the Known Issues section below.

**A feature or guide pack is missing**

- Confirm that you copied every folder from the release ZIP and that its module is enabled at character selection.
- Check `/zgmodules` for the parent feature and pack, then apply and reload. Enabled / not loaded is normal until the pack is needed.

## Update Notes

Back up `WTF` and move the previous `ZygorGuidesViewerRM` and `ZygorGuidesViewerRM_*` folders outside AddOns before installing. Do not merge versions. Restore only custom Guide01–40 files under `ZygorGuidesViewerRM_Guides/Guides` and build01–10 under `ZygorGuidesViewerRM_Talents/ZygorTalentAdvisor/Builds`. Existing saved settings stay in WTF.

To roll back, quit WoW, remove the 28 new folders and restore your previous addon folders and corresponding saved settings. [Detailed instructions and build checks](tools/modules/README.md).

## Maintainer checks

From a tagged release checkout in PowerShell, run `./tools/release/check-release.ps1` to verify release metadata and Lua regressions. The checker ties release revisions to Git commit counts, so documentation-only commits after a release do not imply a new addon version. See the [release checker notes](tools/release/README.md) for pending releases, live-file comparison, and Lua 5.1 validation, and the [module packaging instructions](tools/modules/README.md) for building and verifying the modular ZIP.

## Guide Profiles

- Current default guide content is the remastered, TrinityCore-oriented profile for WotLK 3.3.5a private servers.
- An optional Alliance fallback profile exists at `Guides\Leveling_Original\ZygorGuidesAlliance.lua`.
- That fallback is original, unmodified classic Zygor content and should only be used if the remastered default route is problematic for a specific session.

## Localization

Localization key coverage is complete across shipped locales (`Main` + `NPCs`) with placeholder and format-consistency checks.

Current focus is community QA review:

- natural phrasing in live gameplay context,
- terminology consistency,
- official localized NPC proper names,
- encoding and readability verification.

Localization was largely AI-assisted and should be treated as needing community review until native-speaker QA confirms quality.

### Community Credits

- [`mikki33`](https://github.com/mikki33) for providing Russian localization changes and review updates.
- [`yad`](https://github.com/yad) for the localized quest databases, integration work, and reproducible AzerothCore data generator contributed in pull request #88.
- [`SnaxxNZ`](https://github.com/SnaxxNZ) for researching the Classic Tailoring dataset and the six-profession crafted Gear Finder expansion, including recipe sources and profession requirements.

## Support Wanted (Localization QA)

If you can validate translations in-game, your help is very welcome.

Please report:

- mistranslations,
- awkward phrasing,
- broken placeholders (`%s`, `%d`, `|n`, color codes),
- incorrect NPC names,
- encoding artifacts.

## Safety and Trust

This addon is fully open source and can be inspected before use.

- You can review all files and changes directly in this repository.
- Verify the ZIP against the SHA-256 in the GitHub release notes.

## Changelog

### Revision 268 - 3.1.268

- Corrected Doras's Orgrimmar flight master directions for Wrath: follow the ramp to the top of the zeppelin tower in the Valley of Strength. Thanks to [YunataSavior](https://github.com/YunataSavior) for [#128](https://github.com/ErebusAres/ZygorGuidesRemaster-3.3.5a_WOTLK/issues/128).

### Revision 266 - 3.1.266

- The waypoint arrow now stays in place when you change its scale. Existing positions convert automatically, and Reset Arrow Position works at any scale. Thanks to [opicron](https://github.com/opicron) for the fix and regression test in [#127](https://github.com/ErebusAres/ZygorGuidesRemaster-3.3.5a_WOTLK/pull/127).

### Revision 262 - 3.1.262

- Added `/zgmodules` to control the addon, individual features and guide packs. **Install all 28 folders from the release ZIP.**
- Load guide steps and item data on demand and reduce repeated quest scans during startup and idle play.
- Keep Gear Finder and Gold usable without the viewer. Crafting hides guide actions when the viewer is off.
- Added staged module-state labels and a readable foreground configuration panel. Master off retains only the small loader after reload.

### Revision 261 - 3.0.261

- Named kill buttons no longer target an unrelated loot source on the next line. Target Preview follows unfinished objectives unless you hover over or select a target. Thanks to [Timo425](https://github.com/Timo425) for #124 and #125.
- Added two transparent Minimal viewer styles, including a flush-left layout. Switching away restores the previous display settings.
- Under Maps & Waypoints, choose an arrow style, toggle waypoint text and distance/time separately, or adjust their spacing. Automatic keeps the previous behavior. Thanks to [opicron](https://github.com/opicron) for #121 and #123.

### Revision 260 - 3.0.260

- Clarified how to install and cleanly update the bundled addon without touching saved settings.
- Added a read-only release checker with optional live-folder and Lua 5.1 validation. No gameplay changes.

### Revision 259 - 3.0.259

- Fixed a quest-completion crash when the matching quest has no ID yet. The addon can fall back to tracking completion by title.
- Quest-log headers no longer interfere with matching completion messages to actual quests.

## Notes

- Intended target client is **WotLK 3.3.5a (12340)**.
- It may work on other versions, but compatibility is not guaranteed.
- Talent Advisor is included in `ZygorGuidesViewerRM_Talents`.

## Known Issues

- Arrow scale/position drift:
  - On some setups, changing Waypoint Arrow Scale can shift the arrow position unexpectedly.
  - Resetting arrow position may not fully normalize the anchor in all UI/minimap addon combinations.
  - Status: deferred for now.

- Some imported guides may be incomplete or not fully aligned to 3.3.5a data.
- If a guide behaves incorrectly, report its title and step. You can disable its pack in `/zgmodules`.

## Q&A

**Is this remaster free?**

Yes. This remastered version is and will remain free.

**Where should I download it from?**

Use the packaged ZIP under GitHub Releases, not the source code downloads.

**Are third-party mirrors or repacks safe?**

Not always. Use other sites/downloads at your own risk.

## License

This repository contains Zygor-derived viewer code, remaster contributions, guide/data material, and bundled third-party components.

The classic viewer metadata carried forward by this project declares `## X-License: GPL`, but the upstream material available with this codebase does not identify a specific GPL version. To avoid inventing GPLv2/GPLv3 terms on behalf of upstream copyright holders, this project preserves the upstream `GPL` designation without selecting a version.

That viewer license metadata should not automatically be treated as a blanket license for every guide, database, image, or other third-party content file in the repository. Original Zygor material and bundled third-party components retain their applicable copyright and license terms.

See [LICENSE](LICENSE) for the detailed licensing and attribution notice.

## Credits

Original Zygor Guides concept and content belong to the original creators.

Thanks to [opicron](https://github.com/opicron) for the Minimal viewer and arrow customization, and [Timo425](https://github.com/Timo425) for action targeting and Target Preview improvements. The optional Jame's Guides arrow is by Jamewowpro ([attribution and license](ZygorGuidesViewerRM/Arrows/JamesGuides/NOTICE.txt)).

This remaster focuses on UI/UX modernization, packaging quality, compatibility maintenance, and localization completion for the 3.3.5a player community.

## Example Images

### Module Manager and Gear Finder

The new module manager and master switch are shown in [Modular Loading](#new-in-31-modular-loading) and [Measured Memory Usage](#measured-memory-usage). Gear Finder can run independently of the guide viewer:

<p align="center"><img src="docs/images/3.1.262-gear-finder.png" alt="Native Gear Finder showing a crafted trinket suggestion with Guide Viewer disabled" width="560" /></p>

*Illustrative native 3.1 test; item recommendations vary with character, equipment and filters.*

### New Guide + Options Menus

![options menu display](docs/images/options-menu-display.png)
![guide manager selection preview](docs/images/guide-manager-selection-preview.png)
<img width="1248" height="845" alt="image" src="https://github.com/user-attachments/assets/6d66d7d6-67bc-4c52-bbb5-5cea38e5bbde" />

### New Pointer Arrow

![new pointer arrow](docs/images/new-arrow.gif)

### ... With Colorblind Options

![colorblind deuteran](docs/images/new-arrow-deuteran.gif)
![colorblind protan](docs/images/new-arrow-protan.gif)
![colorblind tritan](docs/images/new-arrow-tritan.gif)

### New And Legacy Looks

<img width="436" height="264" alt="Viewer Step Flow" src="https://github.com/user-attachments/assets/f0dddbf0-7bfa-4b95-a250-0692c7690921" />
<img width="586" height="260" alt="Guide Window Layout" src="https://github.com/user-attachments/assets/e6b85c9c-8835-4e49-96b1-608ad9944b0f" />
<img width="637" height="197" alt="Waypoint and Route Display" src="https://github.com/user-attachments/assets/cd258eb1-ebb6-420d-9516-4abe9d75d88c" />
<img width="443" height="687" alt="Talent Advisor Panel" src="https://github.com/user-attachments/assets/b3f2c2ef-2bef-4ca4-b033-37c314b151d5" />

### New Route and Loop guide modes

<img width="433" height="247" alt="image" src="https://github.com/user-attachments/assets/579b6acb-df5e-4f40-8ef3-7d6b33e1015d" />
<img width="436" height="248" alt="image" src="https://github.com/user-attachments/assets/a845b881-2831-43e3-bd26-5287f9783d68" />
