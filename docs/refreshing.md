# Refreshing & Caching

## When data updates

- All enabled providers refresh together: once at launch, then every 5 minutes (a fixed cadence — there's no setting for it). Opening the popover does not start a second automatic pass. Providers fetch in parallel, so fast cards update without waiting for a slow one; close-together results are briefly grouped so a burst shows as one update and is saved once (adapted from Runway (mstallone/runway) #47, MIT). The batch itself still finishes only after every provider returns; notifications, history sync, and the next five-minute wait begin after that point.
- Turning a provider on (yourself in Customize, or automatically by first-launch/new-provider detection) fetches it promptly instead of waiting out the interval — even when the change lands in the middle of a refresh that's already running.
- An account you add, edit or remove in Settings shows up right away too, without waiting for a refresh that's already running. Picking another config folder makes the card a different account: its old values are cleared and it is fetched at once.
- The Dashboard and Settings footer shows `Next update in Nm`. **Clicking it (or pressing ⌘R while that footer is present)** refreshes immediately, skipping the cache.
- The one-shot `openusage` command reuses this same persisted cache for five minutes, refreshes missing or stale entries without starting the app, and exits. `openusage --force` runs the same forced provider refresh as ⌘R regardless of cache age.
- While a provider is fetching, a small spinner appears next to its name (and one shows in the footer beside the countdown), so you can tell a refresh is in flight rather than wondering if the numbers are stale.
- For Claude, Codex, Cursor, Antigravity, Copilot, Grok, OpenRouter, and Z.ai, the main meters update as soon as the provider
  answers with them, while slower extras (plan, resets, credits, organization billing, local spend) are still loading. Until
  then the other rows keep their last values and the spinner keeps turning. Only the finished refresh is
  cached, synced, used for alerts, or served by the local API; if it fails, the last good values return.
- Within a provider, requests that don't need each other's answer are sent together (Codex, Cursor, Ollama,
  OpenRouter, Z.ai), so slow ones don't add up. Requests that need the main answer or a renewed login still wait.
- With [iCloud Sync](icloud-sync.md) on, a refresh batch writes one machine-history file after the whole
  batch finishes. Manual provider refreshes write after that provider finishes, and adjacent changes are
  debounced into one write. A file whose usage did not change is rewritten only about once an hour.

## Caching

Snapshots are cached on disk and load instantly at launch, so you see your last-known values immediately instead of placeholders — even before the first fetch finishes.

Daily spend history is by far the largest part of a snapshot and rarely changes, so it is kept apart from
the rest, one file per card, under `~/Library/Application Support/OpenUsage/snapshot-history/`. A file is
written only when that card's history changed, so a quiet refresh saves just the current limits and times.
If a file is missing or damaged, only that card's history is gone until its next refresh; its limits still
show at launch, and the CLI still treats the entry as fresh. Replaced files are removed after a few minutes.

Claude and Codex cache entries also remember which account produced them. If you swap the account
signed in at the provider's default home between launches, the previous account's cached values are
discarded at the next launch (the card starts empty and fills on its first fetch) instead of briefly
showing the old account's limits and plan under the new login.

A cached value only counts as *fresh* (skip-a-refresh fresh) when it was fetched **during the current running session**. So a value cached in an earlier session always re-fetches on the first pass after launch — you still see it instantly, but the app never waits out the old interval before getting live numbers. This matters after an update: a new app version refreshes right away instead of showing the previous version's data until its interval lapses. Within a session, a freshly fetched value then counts as fresh for one refresh interval before the next pass re-fetches it.

Claude, Codex, and pi spend history has a separate local-log parse cache under
`~/Library/Application Support/OpenUsage/log-scan-cache/`. It stores parsed usage events before OpenUsage
applies model-rate estimates, so pricing updates take effect without re-reading unchanged JSONL. While
the app runs, each Claude, Codex, Grok, and pi card also keeps its last finished daily totals in memory.
When no log changed, a refresh reuses them; when a log changed, only the days it touches are totaled
again. A new day, time zone, price list, or Fallback Model setting totals everything again, a few days at
a time when the history is large. On
relaunch, an entry is reused only when its path, size, modification time, and parser version still match.
When a supported JSONL file only grows, the scanner resumes from the last complete line and reads only
the appended bytes. A changed prefix, truncated file, incomplete appended line, or unusable parser state
falls back to a full streamed parse instead of dropping that record. Same-home cards share parsed data,
and changing one source file rewrites only that file's record. Old files leave the cache as the history
window advances, and identities unused for 35 days are removed. The app saves this cache shortly after
its first scan and then at most once an hour, because saving after every refresh rewrote the whole record
of each growing file. Quitting in between loses nothing: the next launch reads the lines added since the
last save. The one-shot CLI drains pending writes before it exits.

Claude cards also share the answer to which account each session belongs to, so a session file is
searched for its owner once per change, not once per card. That answer is kept in memory only.

The append-only scanner is adapted from Runway (mstallone/runway, MIT). The Codex line scan checks
event markers in one pass, also adapted from Runway #45.

## When a fetch fails

A failed refresh **never wipes your data**: the last good values stay on screen, and a small warning triangle appears next to the provider's name — hover it for the error message (e.g. "Not logged in"). The error clears on the next successful refresh.

If a provider failed because the Mac had no working connection, it is tried again as soon as the network is
back, usually within a second or two, instead of at the next five-minute pass. This covers waking from sleep,
starting before Wi-Fi has joined, and switching networks. OpenUsage waits for macOS to report the connection,
so nothing polls while you are offline, and providers that are already up to date are not fetched again.

A provider that stops responding altogether is given up on after two minutes. Its spinner stops, the
warning triangle reads "Refresh timed out after 120s", and it is tried again on a later pass — so one
stuck provider can't leave a spinner turning for the rest of the session. The wait is deliberately long:
a healthy provider on a slow network can legitimately take over a minute, and it should be reported as
slow, not as broken.

Log files that were already read by then are kept. Very large histories on a slow Mac can need more than
one refresh the first time, and each one continues where the last stopped.

The last good normalized history is preserved too, so a temporary provider failure—or a successful
limit refresh whose local log scan is temporarily unavailable—does not remove this Mac's previous
contribution from an iCloud-combined spend total.

Rows that have never had data show "No data" rather than made-up numbers.

## Keychain access

Some logins live in your macOS Keychain, and macOS asks before OpenUsage can read them.

- Choose **Always Allow** so later refreshes stay quiet.
- Each login shows one request at a time, and OpenUsage waits for your answer.
- A login that isn't in the Keychain is skipped right away, without starting macOS's `security` tool. OpenUsage checks again on every refresh.
- If you choose **Deny**, OpenUsage stops asking for that login until you refresh manually.

## Stale data

Because a failed refresh keeps the last good values on screen, those values can persist if refreshes keep failing — so a plan or limit that changed on the provider's side could otherwise keep showing the old figures indefinitely. To make that obvious, a small **"Outdated"** tag appears next to the provider's name once its data is more than a couple of refresh cycles old (about ten minutes); hover it for the precise age ("Last updated 3h ago"). The tag stays short so it never crowds a long plan name. When you see it, the numbers below are from that earlier time, not live — usually because the provider is failing to refresh (check the warning triangle) or the Mac was asleep. A successful refresh clears it.
