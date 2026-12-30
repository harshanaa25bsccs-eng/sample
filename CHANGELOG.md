# Changelog

All notable commit-by-commit progressions for this project are documented in this file (most recent first).

---

## [54be953] - 2026-12-30 11:01:20 IST

- **Progression**: `120d723` --> `60679a9` --> `54be953`
- **Old Commit Hash**: `120d723`
- **New Commit Hash**: `54be953`
- **Timestamp (IST)**: `2026-12-30 11:01:20 IST`
- **Commit Message**: `feat: support all 25 voice commands and full VoiceTodo planning suite`

### Progression Summary
Added importance-based task prioritization, daily auto-scheduling, bulk pending reminder creation, and task breakdown into checkable subtasks.
Added balanced 7-day weekly planning, study timetable generation, daily progress tracking with a 7-day trend chart, aisle-grouped shopping lists, and idea-to-action-plan conversion.
Expanded the voice command parser and HomeScreen to accurately handle all 25 core voice commands across create, schedule, manage, complete, and smart flows in English and Tamil.
Added unit tests covering the new services, subtask persistence, and all 25 voice commands.

### Keylogger Report
No keylogger `.log` file was present in `setup/keylogger/Windows/logs/` for this commit.
Only `.gitkeep` exists in that directory, so no session log is available to compare with the staged VoiceTodo changes.

---

## [120d723] - 2026-12-28 11:33:40 IST

- **Progression**: `0bc95d4` --> `120d723`
- **Old Commit Hash**: `0bc95d4`
- **New Commit Hash**: `120d723`
- **Timestamp (IST)**: `2026-12-28 11:33:40 IST`
- **Commit Message**: `feat: add VoiceTodo task manager`

### Progression Summary
Added the Flutter VoiceTodo app for Android and the web, with a responsive dashboard, voice and text task commands, English and Tamil support, and local persistence.
Added task summaries, recurring-task handling, Android reminders, platform permission setup, and focused parser and repository tests.

### Keylogger Report
No keylogger `.log` file was present in `setup/keylogger/Windows/logs/` for this commit.
There is no session log to compare with the staged VoiceTodo app changes.

---

## [a2b4a70] - 2026-12-10 23:51:22 IST

- **Progression**: `a46535e` --> `57bde24` --> `a2b4a70`
- **Old Commit Hash**: `a46535e`
- **New Commit Hash**: `a2b4a70`
- **Timestamp (IST)**: `2026-12-10 23:51:22 IST`
- **Commit Message**: `chore(template): single-copy agent layout and 5-step build prompt`

### Progression Summary
Removed the duplicate root .agents/, keylogger/ and .opencode/commands copies so setup/ is the single home for the agent.
Added a root opencode.json that registers the nested skill, loads setup/AGENTS.md and defines /commit from setup/COMMIT_COMMAND.md.
Renamed the app folder SRC/ to Source-Code/ and rewrote PROMPT.md as a five-step build plan with commit checkpoints, screenshots, APK and AAB output.
Deleted the 53.63 MB apk/app-release.apk artifact and repointed setup docs, SKILL.md and update_changelog.py to setup/ paths.

### Keylogger Report
setup/keylogger/Windows/logs/2026-12-10__22-20-26.log (6.8 KB) covers this session in VS Code on application-02.
It records the OpenCode chat asking which files matter, the request to stop duplicating the agent, and the SRC to Source-Code rename.
It also shows edits to PROMPT.md, README.md and COMMIT_COMMAND.md, plus typing /commit.
A newer log, 2026-12-10__23-00-00.log, is empty, and no root keylogger/ logs exist because that folder was removed.

---

## [a46535e] - 2026-12-10 22:34:40 IST

- **Progression**: `None (Initial Commit)` --> `a46535e`
- **Old Commit Hash**: `None (Initial Commit)`
- **New Commit Hash**: `a46535e`
- **Timestamp (IST)**: `2026-12-10 22:34:40 IST`
- **Commit Message**: `first commit on the opencode`

### Progression Summary
Added the commit-progression-changelog-builder skill and the /commit slash command.
Documented the mandatory two-commit changelog workflow in AGENTS.md and PROMPT.md.
Promoted the keylogger to keylogger/ with logs/.gitkeep tracked and binaries/logs ignored.
Captured the initial project template (docs, assets, APK) in the repository's first commit.

### Keylogger Report
keylogger/Windows/logs/ contains only .gitkeep; no promoted-keylogger .log exists for this session.
The active keylogger is klog_main.exe (pid 11636) running from setup/keylogger/Windows/, writing to setup logs.
Its newest log, 2026-12-10__22-20-26.log, records the VS Code edits and git add/commit typing behind this commit.
No root-path keylog matched this commit; start the promoted keylogger/Windows copy to populate that folder.

---
