# Gotchas: VoiceOver

What a full tour with the screen reader taught, in December 2026. `SpokenScreenTests` and
`SpokenFigureTests` read the same accessibility tree and keep most of it from coming back.

- **Selectable text drops the heading trait.** Inside a view with `.textSelection(.enabled)`, a
  `Text` with `.accessibilityAddTraits(.isHeader)` reaches VoiceOver as plain text. Put
  `.accessibilityElement(children: .combine)` before the trait.
- **The ✓ symbols bring the selected trait along.** `checkmark`, `checkmark.circle.fill` and the
  others make VoiceOver say "selected", and a row that combines its children inherits it: a passed
  test sounded like the chosen one. `accessibilityLabel` doesn't change that; the cure is
  `.accessibilityRemoveTraits(.isSelected)`, on the image or on the row.
- **A focus request in `onAppear` is lost with accessibility on.** The field isn't there yet for the
  focus, and nothing tries again: ⌘K opened and the typing went into the editor underneath. It stays
  that way for the rest of the process, even with VoiceOver turned off. Use `takesFocus`.
- **What changes far from the cursor needs an announcement.** The result of a run, the verdict of an
  answer (`announcesResult`) and the row that ↑ and ↓ reach while the keyboard stays in a field. An
  announcement waits for what is being read to finish: to check one, let VoiceOver go quiet first.
- **A progress bar next to its count is one thing.** Alone, `ZeroSafeProgressBar` says "40%", of
  nothing: hide it, or combine the row.
- **Accessibility only turns on once asked for**, and stays on for the process. A test asks with
  `AXEnhancedUserInterface` and runs in a process of its own (`processExitsWith`).

## On the virtual machine

- Hold Control and Option down and press the other keys. Pressing Control again and again opens the
  Dictation dialog.
- The caption panel shows what is said, so no sound is needed.
- When the app and everything else seem to stop, look at the window server before the app:
  `/usr/bin/log show --predicate 'process == "WindowServer" AND eventMessage CONTAINS "delayed by"'`.
  In zsh, `log` alone is a shell builtin. Both stops in SQL chapter 17 were one 459 s freeze of the
  virtual graphics.
