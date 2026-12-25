# Changelog

*[Deutsche Fassung](CHANGELOG.md)*

All notable changes per version, newest first. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Ready-made packages are available under [Releases](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases).

## [0.9.1.9] – 2026-12-25

### Added

- **Updates inside the game:** “Check for updates” in the main menu looks for a new version, shows what has changed and downloads
  only the parts that differ instead of the whole package. If you like, the game checks by itself when it starts.
- **Extended battlefields (experimental, off by default):** landscape, town and rooms continue around the battlefield and fill
  the whole picture. The edge is shown by darkening, a red line or both (options, “Rules” page, combat).
- All changes are now collected in `CHANGELOG.en.md`.

### Changed

- If you pick a fight in a tavern and get thrown out, you cannot enter it again for a day.
- Name and class in the inventory sit slightly lower.

### Fixed

- Buttons and slots below or next to an open window no longer react to the mouse.
- With the pack donkey unfolded in the inventory, items no longer end up in the body slots behind it by accident.

## [0.9.1.8] – 2026-12-24

### Fixed

- Setup now detects the Steam edition (Realms of Arkania 2 – Star Trail Classic, German version). Previously it aborted with
  “DSA2_CD1.cue and DSA2_CD2.cue are missing”.
- Other disc images (.bin/.cue) of the same CDs are more likely to be detected as well.

## [0.9.1.7] – 2026-12-24

### Changed

- The setup is about 30 % faster.

## [0.9.1.6] – 2026-12-24

### Fixed

- The setup no longer needs Git to be installed (it stopped at 68 % with “WinError 2”).

## [0.9.1.5] – 2026-12-23

First public version.
