# Changelog

## [1.1.1] - 2026-12-23

- Fix a crash (stack overflow) when the JSON-RPC compatibility patch is applied more than once. The stdio transport patch is now a prepended module and has specs
- Fix all RuboCop offenses without inline disables, apart from a few documented exceptions. Long methods are split into small helpers with unchanged output, and `.rubocop.yml` now counts heredocs as one line and skips the tool schema DSL in `BlockLength`
- Speed up the spec suite from about 8s to 3s. The smoke specs launch the executable once per distinct command instead of once per example, and the `osascript` timeout specs use a shorter timeout

## [1.1] - 2026-11-17

- Fix `hasNote: false` excluding tasks with empty notes
- Stop task queries returning each project's root task as a task
- Escape names in AppleScript JSON replies so a `"` or `\` in a name no longer makes a saved change report as failed
- Keep line breaks in notes written by `add_omnifocus_task`, `add_project` and `edit_item`
- Support nested tag paths such as `"Work/Mac"` in `tags`, `addTags`, `removeTags` and `replaceTags`. A tag name containing `/` is now read as a path
- Add `appendNote` and `noteReplacements` to `edit_item` so part of a note can change without rewriting it

## [1.0.2] - 2026-07-02

- Remove `bundler/setup` from the executable so the gem runs correctly when
  installed outside a Bundler-managed environment
- Refactor database stats generator to eliminate circular logic
- Remove unused `BatchReport` and `QueryOmnifocusFormatter` classes
- Reorganise spec suite into per-class files

## [1.0.1] - 2026-06-27

- Fix UTF-8/US-ASCII encoding on stdio so MCP clients receive valid JSON-RPC messages
- Add `--version` / `-v` CLI flags and log server version on startup
- Omit empty date and numeric filters from query result formatting

## [1.0.0] - 2026-05-31

- Initial release
