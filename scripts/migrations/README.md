# Version migrations (aes-update.sh)

One script per version, `<X.Y.Z>.sh`, run by `aes-update.sh` when a project goes from an older version to that one or a newer one. It receives `<worktree> <from> <to>`, works only inside the worktree, and prints one line per point:

- `ok|<what it did>`
- `todo|<what a person must do>|<command or skill that does it>` (goes to the PR's checklist)
- `fail|<why the update cannot go on>|<command that fixes it>`

A migration does what can be done mechanically and says exactly what cannot. It never guesses a project's stack or its conventions.
