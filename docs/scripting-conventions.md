# Scripting conventions

Use the [upstream reference](upstream-reference.md) before implementing a
feature. Start with DR-Scripts, use the smallest verified YAML override, and
compose documented libraries only when upstream scripts do not cover the
need. Keep character-specific values in profiles rather than in Ruby.
Prefer truthful `unknown` output over guessing at cache defaults. Treat
YAML tag support in Lich as different from generic safe offline parsing.

Use snake_case Ruby identifiers, two-space indentation, and UTF-8/LF.
Standalone project validation may use standard Ruby dependencies; avoid
extra gems in runtime scripts. Use `.lic` entry points named `zovos-*`. Keep
PowerShell compatible with Windows PowerShell 5.1, quote paths, and pass
literal paths to filesystem operations.

**Never write a line that is only a word and a colon in a `.lic` file**,
such as `Usage:`, not even inside a `=begin`/`=end` comment. Lich reads
every such line as a script label (`/^([\d_\w]+):$/` in `Script#initialize`),
cuts the file there and runs the pieces separately, so the script fails with
a syntax error at start. Put text after the colon or use several words
(`How to use:`). The unit tests load each script through
`tests/support/lich_script.rb`, which refuses a file with such a line.

Give Ruby helpers a different basename from any `.lic` entry point. Lich
considers both `.rb` and `.lic` when resolving a bare script name and does
not prefer `.lic` over a helper with the same basename.

## Runtime safety and observability

- No autostart, skill scheduler, movement, or recovery loop by default.
  Remain present and responsive under the
  [scripting policy](https://elanthipedia.play.net/Policy:Scripting_policy).
- For each future active action require verified prerequisites, a meaningful
  success response/state check and a bounded failure/cancellation path.
  Unexpected injury, bleeding, shock, low resources, missing gear,
  engagement, immobilization, stun, death, navigation errors and disconnects
  stop the script; do not guess an escape route, follow-up cast, or restart.
- Use monotonic time for durations and timeouts, UTC timestamps for logs,
  and brief `DEBUG`, `INFO`, `WARN`, or `ERROR` messages. Report operation,
  outcome, reason and duration; add bounded retry counts only if there are
  retries. Never log credentials, account data or full transcripts.
- Do not hide runtime exceptions. Distinguish invalid inputs and unavailable
  state from defects. `zovos-status` has no waits, retries or dependent
  scripts to cancel or clean up. `zovos-titles` sends one `TITLE PRE LIST`
  per category, waits at most two seconds for each list, saves nothing from
  a failed or stopped scan, and is stopped with `;kill zovos-titles`.
  `zovos-train` sends no game commands. It starts exactly one script, the
  one named on its command line, and stops only that script and a `go2`
  that began after it; it will not start beside a running copy or a running
  `go2`. Its waits are bounded: an optional `max=<minutes>` limit (never
  applied to a hunt), a 60-second wait when a block without a T2 cooldown
  does not run, and a 30-minute back-off after three runs with no progress.
  Before and after the block it checks for death, stun, bleeding and
  `health_threshold`, and asks T2 to shut down rather than attempt any
  recovery. `;kill zovos-train` stops its script and records the block as
  interrupted. `zovos-guardian` sends nothing, polls cached state every five
  seconds, and exits a minute after the hunt scripts are gone or after four
  hours. A longer script must clean up only resources it owns, and document
  how to stop it under Lich.

For future text parsing, capture representative and adversarial *synthetic
or sanitized* fixtures before implementing. Test delayed, absent, duplicate,
unexpected and ambiguous responses. Test cancellation deadlines and retry
limits offline; only a separate attended check can validate live behavior.
