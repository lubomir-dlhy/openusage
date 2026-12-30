# Changelog

## v0.7.22

### Bug Fixes
- Replacing an account's login never shows the old account's numbers on the new one, and editing an account keeps the Codex cards that were already found ([#58](https://github.com/lubomir-dlhy/openusage/pull/58)) by @lubomir-dlhy
- A replaced account no longer inherits the old account's offline retry ([#38](https://github.com/lubomir-dlhy/openusage/pull/38)) by @lubomir-dlhy

### Chores
- The main meters show before slower optional requests finish, also for Copilot and Antigravity ([#37](https://github.com/lubomir-dlhy/openusage/pull/37)) ([#55](https://github.com/lubomir-dlhy/openusage/pull/55)) by @lubomir-dlhy
- Independent provider requests are sent together, and account changes apply during a running refresh ([#60](https://github.com/lubomir-dlhy/openusage/pull/60)) ([#58](https://github.com/lubomir-dlhy/openusage/pull/58)) by @lubomir-dlhy
- Offline failures retry as soon as the network is back ([#38](https://github.com/lubomir-dlhy/openusage/pull/38)) by @lubomir-dlhy
- The dashboard opens without redrawing every row, a change redraws only its own card, and drag-to-reorder moves only the lifted card ([#30](https://github.com/lubomir-dlhy/openusage/pull/30)) ([#43](https://github.com/lubomir-dlhy/openusage/pull/43)) ([#35](https://github.com/lubomir-dlhy/openusage/pull/35)) by @lubomir-dlhy
- Launch and the CLI no longer wait 5 seconds for a slow login shell ([#44](https://github.com/lubomir-dlhy/openusage/pull/44)) ([#56](https://github.com/lubomir-dlhy/openusage/pull/56)) by @lubomir-dlhy
- Finished spend totals are reused when local logs have not changed, large histories use less memory, and Claude cards share session ownership ([#36](https://github.com/lubomir-dlhy/openusage/pull/36)) ([#42](https://github.com/lubomir-dlhy/openusage/pull/42)) ([#48](https://github.com/lubomir-dlhy/openusage/pull/48)) by @lubomir-dlhy
- Unlisted model names are priced without re-reading the catalog ([#49](https://github.com/lubomir-dlhy/openusage/pull/49)) by @lubomir-dlhy
- Daily history and iCloud history are written only when they changed ([#46](https://github.com/lubomir-dlhy/openusage/pull/46)) ([#33](https://github.com/lubomir-dlhy/openusage/pull/33)) by @lubomir-dlhy
- Logins that are not in the Keychain no longer start the security tool ([#45](https://github.com/lubomir-dlhy/openusage/pull/45)) by @lubomir-dlhy
- Codex reset credits and the renewal date are asked for hourly, and Antigravity stops after both cloud hosts stay silent ([#59](https://github.com/lubomir-dlhy/openusage/pull/59)) ([#61](https://github.com/lubomir-dlhy/openusage/pull/61)) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.21...v0.7.22](https://github.com/lubomir-dlhy/openusage/compare/v0.7.21...v0.7.22)

- [59e4d69a](https://github.com/lubomir-dlhy/openusage/commit/59e4d69a3416dfdafc1b8b6362f56c705109b620) perf(sync): stop rewriting and re-reading unchanged iCloud history by @lubomir-dlhy
- [e7f9c908](https://github.com/lubomir-dlhy/openusage/commit/e7f9c908b9cb0875528954d6ed47890a9cc562d0) perf(logs): reuse finished spend totals when local logs have not changed by @lubomir-dlhy
- [adede93e](https://github.com/lubomir-dlhy/openusage/commit/adede93e74bcdd3effea2e202d24f964cc85ba05) perf(dashboard): move only the lifted card while dragging by @lubomir-dlhy
- [155f7497](https://github.com/lubomir-dlhy/openusage/commit/155f7497433e99784673e9fc11ddc77df0af1e2a) perf(refresh): show main meters before optional requests finish by @lubomir-dlhy
- [c8e5e4e5](https://github.com/lubomir-dlhy/openusage/commit/c8e5e4e59eaf137acef253e97656e5727240b248) perf(popover): open the dashboard without re-rendering every row by @lubomir-dlhy
- [bd633321](https://github.com/lubomir-dlhy/openusage/commit/bd633321c124015b2b3332760fdb5e2434cd716f) perf(refresh): retry offline failures as soon as the network is back by @lubomir-dlhy
- [e9d85feb](https://github.com/lubomir-dlhy/openusage/commit/e9d85febb3318aec472e85be212fbb4efd5032f3) style(dashboard): keep the overlay block so parallel changes merge cleanly by @lubomir-dlhy
- [78292f43](https://github.com/lubomir-dlhy/openusage/commit/78292f43046771b960b71f1132f0ffe107f9650b) refactor(popover): take PopoverClock from the stopped-clocks change by @lubomir-dlhy
- [df588bd3](https://github.com/lubomir-dlhy/openusage/commit/df588bd31e6e9bf0ad701e4b84f9e9078493041e) perf(logs): share repeated texts and total large histories in batches by @lubomir-dlhy
- [da409930](https://github.com/lubomir-dlhy/openusage/commit/da4099306e97d1c74fb84b8dcf778a0ae0665543) perf(dashboard): redraw one card instead of all of them by @lubomir-dlhy
- [330d5f25](https://github.com/lubomir-dlhy/openusage/commit/330d5f254dbc6c77911cd785c6b6becc3452567a) perf(launch): keep a slow login shell running and save its settings by @lubomir-dlhy
- [1bc4e77d](https://github.com/lubomir-dlhy/openusage/commit/1bc4e77d3e3fc648052c2b4f92882bff8c779b58) perf(keychain): skip the security tool when a login is not in the Keychain by @lubomir-dlhy
- [fd36704c](https://github.com/lubomir-dlhy/openusage/commit/fd36704cdcbfd929b95e53164d01a2c04b6cc3cd) perf(cache): write each card's daily history only when it changed by @lubomir-dlhy
- [eb76346d](https://github.com/lubomir-dlhy/openusage/commit/eb76346dd006c89cc2e8004ed1587ffdb34b6430) perf(claude): share session ownership between cards by @lubomir-dlhy
- [565cf710](https://github.com/lubomir-dlhy/openusage/commit/565cf71042693eddf3746e3c413165748b5e898b) docs(claude): describe shared session ownership by @lubomir-dlhy
- [bf83c302](https://github.com/lubomir-dlhy/openusage/commit/bf83c3026f6749b2a8087b5f1ed37a866443cea1) perf(pricing): look up unlisted model names without re-reading the catalog by @lubomir-dlhy
- [329d99fc](https://github.com/lubomir-dlhy/openusage/commit/329d99fc30e8dc2ee77b749bdf334d8ee35c9ca5) perf(refresh): early meters for Copilot and Antigravity, skip silent ports by @lubomir-dlhy
- [535d5f05](https://github.com/lubomir-dlhy/openusage/commit/535d5f053954f694ffd3b6a0e5f4096c6e74ecbe) perf(cli): stop the 5 s stall when a read starts the login shell in a terminal by @lubomir-dlhy
- [9eaf4a54](https://github.com/lubomir-dlhy/openusage/commit/9eaf4a54e4f3dc51ebed79dcc1adf5e56dacd7c0) perf(refresh): apply account and provider changes during a running refresh by @lubomir-dlhy
- [0b1c345c](https://github.com/lubomir-dlhy/openusage/commit/0b1c345c7282364a8b41fb5437b5ebe5976d1417) perf(refresh): send independent provider requests together by @lubomir-dlhy
- [d5dc62f3](https://github.com/lubomir-dlhy/openusage/commit/d5dc62f3cbc9b83a993cf0303a9ac32647c0d05b) fix(refresh): never show a replaced account the old account's numbers by @lubomir-dlhy
- [ac2cadbc](https://github.com/lubomir-dlhy/openusage/commit/ac2cadbccdbbae22bc454cbbbe6fd54ed1986cf0) refactor(refresh): keep the login generations beside the runtimes by @lubomir-dlhy
- [4f06a409](https://github.com/lubomir-dlhy/openusage/commit/4f06a409bcd57d03bb2ac3b9f03cfbc38137fef5) perf(codex): ask for reset credits and the renewal date hourly by @lubomir-dlhy
- [ad50ef27](https://github.com/lubomir-dlhy/openusage/commit/ad50ef27e9dc06b6b77c04fc9deff5fcc5566a99) perf(antigravity): stop after both cloud hosts stay silent by @lubomir-dlhy
- [aaf2660c](https://github.com/lubomir-dlhy/openusage/commit/aaf2660c7f872d791b576acdf00253615b163f99) refactor(cursor): keep the spend rows code as on main by @lubomir-dlhy
- [060a55e4](https://github.com/lubomir-dlhy/openusage/commit/060a55e497faa8d42401091b04887c66834127b1) test: make the shared fakes safe for overlapping requests by @lubomir-dlhy
- [c3c4ea1b](https://github.com/lubomir-dlhy/openusage/commit/c3c4ea1b427c0e16bfb0281a6ffc086d4abea379) fix(accounts): keep found Codex cards when an account is edited by @lubomir-dlhy
- [9eca09e0](https://github.com/lubomir-dlhy/openusage/commit/9eca09e0bc31fd059a8741c651550325de81e03c) fix(refresh): forget a replaced account's offline failure by @lubomir-dlhy

## v0.7.21

### Bug Fixes
- The dashboard opens above other apps' windows on macOS 27 ([#19](https://github.com/lubomir-dlhy/openusage/pull/19), upstream [#1782](https://github.com/robinebers/openusage/pull/1782)) by @lubomir-dlhy
- The dashboard opens at full height when macOS hides the menu bar icon ([#62](https://github.com/lubomir-dlhy/openusage/pull/62), upstream [#1837](https://github.com/robinebers/openusage/pull/1837)) by @lubomir-dlhy
- Long usage-log scans no longer run out of file descriptors ([#22](https://github.com/lubomir-dlhy/openusage/pull/22)) by @lubomir-dlhy
- Harden the in-process Antigravity conversation reader ([#34](https://github.com/lubomir-dlhy/openusage/pull/34)) by @lubomir-dlhy
- Small fixes to the accounts table, account form and settings ([#29](https://github.com/lubomir-dlhy/openusage/pull/29)) by @lubomir-dlhy
- Adding an account keeps other providers' metrics and stars, and a failed icon save is logged and keeps the previous icon ([#32](https://github.com/lubomir-dlhy/openusage/pull/32)) by @lubomir-dlhy

### Refactor
- Remove unused and duplicate fork code ([#31](https://github.com/lubomir-dlhy/openusage/pull/31)) by @lubomir-dlhy

### Chores
- Update Sparkle to 2.11.1 for its updater security fixes ([#19](https://github.com/lubomir-dlhy/openusage/pull/19), [#62](https://github.com/lubomir-dlhy/openusage/pull/62)) by @lubomir-dlhy
- First usage-log scan is 6–10x faster, and only the logs that decide a card's spend are read ([#27](https://github.com/lubomir-dlhy/openusage/pull/27), [#28](https://github.com/lubomir-dlhy/openusage/pull/28)) by @lubomir-dlhy
- Read only new lines of growing pi and Grok sessions ([#26](https://github.com/lubomir-dlhy/openusage/pull/26)) by @lubomir-dlhy
- Read Antigravity conversation databases in-process ([#25](https://github.com/lubomir-dlhy/openusage/pull/25)) by @lubomir-dlhy
- Skip rescanning an unchanged OpenCode database ([#24](https://github.com/lubomir-dlhy/openusage/pull/24)) by @lubomir-dlhy
- Stop re-checking denied Copilot organizations on every refresh ([#23](https://github.com/lubomir-dlhy/openusage/pull/23)) by @lubomir-dlhy
- The CLI answers fresh cached reads without starting the login shell, and refreshes all accounts of a family at once ([#21](https://github.com/lubomir-dlhy/openusage/pull/21), [#40](https://github.com/lubomir-dlhy/openusage/pull/40)) by @lubomir-dlhy
- Keep only a small copy of custom account icons in memory ([#39](https://github.com/lubomir-dlhy/openusage/pull/39)) by @lubomir-dlhy
- Stop the countdown clocks while the popover is closed ([#41](https://github.com/lubomir-dlhy/openusage/pull/41)) by @lubomir-dlhy
- Save the log parse cache at most once an hour, and continue a timed-out log scan instead of starting over ([#47](https://github.com/lubomir-dlhy/openusage/pull/47), [#57](https://github.com/lubomir-dlhy/openusage/pull/57)) by @lubomir-dlhy
- A stuck login read no longer holds up other providers ([#50](https://github.com/lubomir-dlhy/openusage/pull/50)) by @lubomir-dlhy
- Ask macOS for the Launch at Login status only when needed ([#51](https://github.com/lubomir-dlhy/openusage/pull/51)) by @lubomir-dlhy
- The local HTTP API reuses encoded usage and frees stalled connections ([#52](https://github.com/lubomir-dlhy/openusage/pull/52)) by @lubomir-dlhy
- Copy a share card without redrawing the dashboard ([#54](https://github.com/lubomir-dlhy/openusage/pull/54)) by @lubomir-dlhy
- Update actions/checkout in the upstream workflows ([#20](https://github.com/lubomir-dlhy/openusage/pull/20)) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.20...v0.7.21](https://github.com/lubomir-dlhy/openusage/compare/v0.7.20...v0.7.21)

- [fc828607](https://github.com/lubomir-dlhy/openusage/commit/fc828607b70217f6cd511ed598a565976f5eda14) fix(menu-bar): keep the dashboard above other apps by @lubomir-dlhy
- [0c5e8859](https://github.com/lubomir-dlhy/openusage/commit/0c5e88597a6bca565d08fad982a10f59a4eb1f1a) chore(deps): bump Sparkle from 2.10.0 to 2.11.0 by @lubomir-dlhy
- [3c9b8fb7](https://github.com/lubomir-dlhy/openusage/commit/3c9b8fb7a57bdf23f0e020e172955c9810e08894) ci: update actions/checkout in the upstream workflows by @lubomir-dlhy
- [b4665904](https://github.com/lubomir-dlhy/openusage/commit/b46659047bfeb3665d1b39e9fd695925e45e4abd) perf(cli): answer fresh cached reads without starting the login shell by @lubomir-dlhy
- [4a9c458b](https://github.com/lubomir-dlhy/openusage/commit/4a9c458bc08e7ff4001c2d654d4303c81fab1ef7) fix(subprocess): release pipe descriptors after every call by @lubomir-dlhy
- [d1af7246](https://github.com/lubomir-dlhy/openusage/commit/d1af724672bd6e63dbed613623bb6c1560d3096a) perf(copilot): stop re-checking denied organizations every refresh by @lubomir-dlhy
- [0d4977da](https://github.com/lubomir-dlhy/openusage/commit/0d4977da1228a853dad072d730a378ad5d5cdb84) perf(opencode): skip rescanning an unchanged database by @lubomir-dlhy
- [2e71cce7](https://github.com/lubomir-dlhy/openusage/commit/2e71cce7f38a3b19f72e969f1e5d811112942340) perf(antigravity): read conversation databases in-process by @lubomir-dlhy
- [e1c16971](https://github.com/lubomir-dlhy/openusage/commit/e1c16971456e6b02f9055e1e189da14b4272ec6a) perf(logs): read only new lines of growing pi and Grok sessions by @lubomir-dlhy
- [4bcf471d](https://github.com/lubomir-dlhy/openusage/commit/4bcf471d37a960fbdcd3215e1207b9b9fd603288) perf(logs): parse log timestamps without the shared formatter by @lubomir-dlhy
- [10fb1594](https://github.com/lubomir-dlhy/openusage/commit/10fb1594944eca01427689a98af9e621b62379cb) perf(claude): read only the session logs that decide a card's spend by @lubomir-dlhy
- [9a025950](https://github.com/lubomir-dlhy/openusage/commit/9a025950abe228c16efdd4bbf194bbfa4cc486cc) refactor(ui): simplify the accounts table, account form and billing by @lubomir-dlhy
- [4229701a](https://github.com/lubomir-dlhy/openusage/commit/4229701a4548d2ef90fdbc8dd240c039c4e5b53c) refactor(claude): remove the unused profile plan mapper by @lubomir-dlhy
- [b1b541b5](https://github.com/lubomir-dlhy/openusage/commit/b1b541b5c5e972723c1e33379f9f062a9c94c44d) refactor(providers): drop unused account property and duplicate factories by @lubomir-dlhy
- [27528da0](https://github.com/lubomir-dlhy/openusage/commit/27528da081a2e38707438ab5aab0e4dd081c1bfb) refactor(accounts): remove unused account store code by @lubomir-dlhy
- [c54916b9](https://github.com/lubomir-dlhy/openusage/commit/c54916b9543f222048da3f3a8f1a8afaa1887f07) chore: tidy misplaced and outdated comments by @lubomir-dlhy
- [d948ea97](https://github.com/lubomir-dlhy/openusage/commit/d948ea977754c75b7600c8a4f7199b5a88aa2dc8) fix(accounts): keep other providers' metrics and stars when an account is added by @lubomir-dlhy
- [2d7735f5](https://github.com/lubomir-dlhy/openusage/commit/2d7735f5593fae14310e708ab5e612311ab79873) fix(accounts): log a failed icon save and keep the previous icon by @lubomir-dlhy
- [4162d9e3](https://github.com/lubomir-dlhy/openusage/commit/4162d9e3aeb017c9ef31e74e162903b7b2e10231) fix(antigravity): harden the in-process conversation reader by @lubomir-dlhy
- [84c52dd9](https://github.com/lubomir-dlhy/openusage/commit/84c52dd91f3afd0abd9b55063b48f936a065e697) perf(accounts): keep only a small copy of custom icons in memory by @lubomir-dlhy
- [b6b9d9ae](https://github.com/lubomir-dlhy/openusage/commit/b6b9d9aeccbaa5f0d3500d80302b7dd3ec343c6a) perf(cli): refresh all accounts of a family at the same time by @lubomir-dlhy
- [7bf2e03a](https://github.com/lubomir-dlhy/openusage/commit/7bf2e03a3c944b94888474050eb5ad1bb8b7b99d) perf(popover): stop the countdown clocks while the popover is closed by @lubomir-dlhy
- [7cfbe37c](https://github.com/lubomir-dlhy/openusage/commit/7cfbe37c041d2ee6ed208f73366b7eec06c0f403) perf(logs): save the log parse cache at most once an hour by @lubomir-dlhy
- [bd473691](https://github.com/lubomir-dlhy/openusage/commit/bd473691bf699a9b265b09fe23df4c415c631a17) perf(refresh): keep a stuck login read from holding up other providers by @lubomir-dlhy
- [3c97c9cf](https://github.com/lubomir-dlhy/openusage/commit/3c97c9cfae0e2b43d3caf8fb36879a7172e1fb31) perf(settings): ask macOS for the Launch at Login status only when needed by @lubomir-dlhy
- [5843f904](https://github.com/lubomir-dlhy/openusage/commit/5843f9048ba14360496d8c454e0b1f0c44f2de68) perf(local-api): reuse encoded usage and free stalled connections by @lubomir-dlhy
- [d3bc489f](https://github.com/lubomir-dlhy/openusage/commit/d3bc489f6f3e3d99c0c0d4e78d7e35cd4e8f90ff) perf(share): copy a share card without redrawing the dashboard by @lubomir-dlhy
- [ac8d115e](https://github.com/lubomir-dlhy/openusage/commit/ac8d115e2e341dcdbe6a629c938fca0803b0eb12) perf(logs): continue a timed-out log scan instead of starting over by @lubomir-dlhy
- [c4ce0498](https://github.com/lubomir-dlhy/openusage/commit/c4ce04987a79c7140a11d402c8d5a907eea41174) fix(ui): keep the original accounts design and fix its small problems by @lubomir-dlhy
- [eab8360f](https://github.com/lubomir-dlhy/openusage/commit/eab8360fe05c21f137e7fc15696a773440356e48) chore(deps): bump Sparkle from 2.11.0 to 2.11.1 by @lubomir-dlhy
- [d35ce383](https://github.com/lubomir-dlhy/openusage/commit/d35ce38329d619d9f60b56c59fe4834183e098b7) fix(panel): open at full height when macOS hides the menu bar item by @lubomir-dlhy

## v0.7.20

### Bug Fixes
- Settings unloads when the panel closes, fixing a slow memory leak (~300 MB after a few days) after any visit to Settings ([#17](https://github.com/lubomir-dlhy/openusage/pull/17), upstream [#1762](https://github.com/robinebers/openusage/pull/1762)) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.19...v0.7.20](https://github.com/lubomir-dlhy/openusage/compare/v0.7.19...v0.7.20)

- [7100833](https://github.com/lubomir-dlhy/openusage/commit/71008332ca9d4c73bbb5726461404dcce46a540d) fix(dashboard): unmount Settings when the panel closes by @lubomir-dlhy

## v0.7.19

### New Features
- First-launch welcome screen that asks only after you pick providers ([#1380](https://github.com/robinebers/openusage/pull/1380)) by @robinebers
- Claim Claude usage-limit resets from the resets popover ([#1413](https://github.com/robinebers/openusage/pull/1413)) by @robinebers
- Antigravity Argon quota and pricing ([#1395](https://github.com/robinebers/openusage/pull/1395)) by @validatedev

### Bug Fixes
- Claude: Max 5x now reads **Max** and Max 20x reads **Ultra**, matching Anthropic's new plan names; Retry-After waits are capped at an hour ([#16](https://github.com/lubomir-dlhy/openusage/pull/16)) by @lubomir-dlhy
- Cursor: read unified (Cursor + X + Grok) accounts the way Cursor's dashboard does, and read Extra Usage spend from the same budget as its limit ([#16](https://github.com/lubomir-dlhy/openusage/pull/16)) by @lubomir-dlhy
- Antigravity: ask the daily quota host first and send the hub client identity so the Argon quota shows ([#16](https://github.com/lubomir-dlhy/openusage/pull/16)) by @lubomir-dlhy
- Ollama accepts free-plan accounts with no included allowance; Grok shows its pay-as-you-go cap in dollars; a Z.ai 401 inside an OK response counts as a rejected key; a Copilot 403 with rate-limit headers counts as a rate limit ([#16](https://github.com/lubomir-dlhy/openusage/pull/16)) by @lubomir-dlhy
- Reject provider numbers too large to store, and stop caching provider responses on disk ([#16](https://github.com/lubomir-dlhy/openusage/pull/16)) by @lubomir-dlhy
- Reset-claim services are rebuilt when accounts change, so claims go to the right account ([#15](https://github.com/lubomir-dlhy/openusage/pull/15)) by @lubomir-dlhy
- Stop repeat Keychain popups and keep Always Allow ([#1372](https://github.com/robinebers/openusage/pull/1372), [#1379](https://github.com/robinebers/openusage/pull/1379)) by @robinebers
- Check Claude reset grants hourly instead of on every refresh ([#1367](https://github.com/robinebers/openusage/pull/1367)) by @robinebers
- Move the dashboard caret below expanded metrics ([#1382](https://github.com/robinebers/openusage/pull/1382)) by @robinebers
- Cursor: Enterprise badge and Extra Usage from usage-summary ([#1409](https://github.com/robinebers/openusage/pull/1409)) by @dariocurr
- Cursor: fetch spend history day by day and keep finished days per account ([#1373](https://github.com/robinebers/openusage/pull/1373)) by @robinebers
- Antigravity: restore Gemini meters and plan badge from Cloud Code ([#1407](https://github.com/robinebers/openusage/pull/1407)) by @validatedev
- Ollama: read credits and limits from /api/balance ([#1368](https://github.com/robinebers/openusage/pull/1368)) by @robinebers
- OpenCode: keep reading auth.json on OpenCode 1 databases ([#1365](https://github.com/robinebers/openusage/pull/1365)) by @robinebers
- Codex: Dashboard link points at chatgpt.com/settings/usage ([#1364](https://github.com/robinebers/openusage/pull/1364)) by @robinebers; auto-review is free from October 6 ([#1354](https://github.com/robinebers/openusage/pull/1354)) by @validatedev
- Pricing: accept the -n shorthand for Gemini none effort ([#1371](https://github.com/robinebers/openusage/pull/1371)) by @validatedev

### Refactor
- Read only the new lines of growing Claude and Codex logs ([#1383](https://github.com/robinebers/openusage/pull/1383)) by @robinebers
- Find Claude and Codex accounts off the main thread at launch ([#1384](https://github.com/robinebers/openusage/pull/1384)) by @robinebers
- Check each Codex log line for event markers in one pass ([#1390](https://github.com/robinebers/openusage/pull/1390)) by @robinebers
- Coalesce refresh-end work ([#1391](https://github.com/robinebers/openusage/pull/1391)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.18...v0.7.19](https://github.com/lubomir-dlhy/openusage/compare/v0.7.18...v0.7.19)

Syncs upstream v0.7.16 ([#15](https://github.com/lubomir-dlhy/openusage/pull/15)) and hand-ports a set of upstream 0.8 fixes onto the 0.7 line ([#16](https://github.com/lubomir-dlhy/openusage/pull/16)).

## v0.7.18

### New Features
- Read real Claude billing dates through Claude Desktop's signed-in claude.ai session (opt-in: Customize → Billing → Read From Claude Desktop), including Parall-wrapped Desktop profiles ([#14](https://github.com/lubomir-dlhy/openusage/pull/14)) by @lubomir-dlhy
- Set a Billing Day per account in Customize for accounts whose provider doesn't report one ([#14](https://github.com/lubomir-dlhy/openusage/pull/14)) by @lubomir-dlhy
- Billing tags show what happens next: renews, a cancelled plan ending ("Ends 14 Nov"), or a scheduled upgrade/downgrade ("↓ Max 5x 26 Nov") ([#14](https://github.com/lubomir-dlhy/openusage/pull/14)) by @lubomir-dlhy

### Bug Fixes
- Fix wrong payment dates: Codex now reads the account's real renewal from ChatGPT (the login-token date lagged upgrades by months), and Claude no longer guesses from the subscription start date ([#14](https://github.com/lubomir-dlhy/openusage/pull/14)) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.17...v0.7.18](https://github.com/lubomir-dlhy/openusage/compare/v0.7.17...v0.7.18)

- [72190ba](https://github.com/lubomir-dlhy/openusage/commit/72190bac52831c6aa23452a14da76466a05b2bbb) fix(billing): real renewal dates and subscription status for Claude and Codex by @lubomir-dlhy

## v0.7.17

### Bug Fixes
- Show one row per Claude login: a hand-added account signed into the same account and organization as a discovered one folds into it, so its limits and spend stay together ([#12](https://github.com/lubomir-dlhy/openusage/pull/12)) by @lubomir-dlhy
- Tidier Compact account table: rows start folded, reset times shorten instead of getting cut off, and unfolded details sit in an inset under their row ([#12](https://github.com/lubomir-dlhy/openusage/pull/12)) by @lubomir-dlhy
- Larger, easier-to-read type and tags in the account table, with renewal and reset tags side by side on their own line ([#12](https://github.com/lubomir-dlhy/openusage/pull/12)) by @lubomir-dlhy
- Show how many days are left until renewal (`5 Nov · 26d`) and spend as `$10.4K / 30 days` ([#12](https://github.com/lubomir-dlhy/openusage/pull/12)) by @lubomir-dlhy
- Narrower credits column with compact amounts (`$2.5K`), giving the limit bars more room ([#12](https://github.com/lubomir-dlhy/openusage/pull/12)) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.16...v0.7.17](https://github.com/lubomir-dlhy/openusage/compare/v0.7.16...v0.7.17)

## v0.7.16

### New Features
- Fold several accounts of one provider into a single table card in Compact mode, with credit columns, the soonest reset, subscription renewal dates, and a 30-day spend total in the header by @lubomir-dlhy
- Show Claude Usage Credits from the usage endpoint's spend block by @lubomir-dlhy
- Show the exact ChatGPT credit balance with its USD value, and Pro's Luna Reserve weekly pool, for Codex by @lubomir-dlhy
- Widen the menu-bar panel and fit Compact meters on one line by @lubomir-dlhy
- Show one Codex card per account across Codex homes and pi logins, and keep their tokens refreshed ([#1321](https://github.com/robinebers/openusage/pull/1321), [#1322](https://github.com/robinebers/openusage/pull/1322)) by @robinebers
- Show Claude usage-limit reset grants in a Rate Limit Resets row ([#1290](https://github.com/robinebers/openusage/pull/1290)) by @robinebers
- Add Report an Issue to the Options menu ([#1343](https://github.com/robinebers/openusage/pull/1343)) by @robinebers
- Price Codex Ultrafast and GPT-6 Sol models, Claude Sonnet 5.5, and Cursor Grok 4.7 / grok-bot-cua ([#1327](https://github.com/robinebers/openusage/pull/1327), [#1329](https://github.com/robinebers/openusage/pull/1329), [#1286](https://github.com/robinebers/openusage/pull/1286)) by @robinebers

### Bug Fixes
- Discover underscore-named sibling Codex homes (`~/.codex_*`) by @lubomir-dlhy
- Bring back Codex local spend per signed-in folder and keep slow history scans from blocking live quota ([#1349](https://github.com/robinebers/openusage/pull/1349), [#1338](https://github.com/robinebers/openusage/pull/1338)) by @robinebers
- Update Codex plan names and keep header labels visible ([#1332](https://github.com/robinebers/openusage/pull/1332)) by @validatedev
- Attribute OpenCode 2 ChatGPT OAuth usage to Codex ([#1284](https://github.com/robinebers/openusage/pull/1284)) by @validatedev
- Keep Codex tiers on tierless settings records and price Ultrafast -fast slugs correctly ([#1331](https://github.com/robinebers/openusage/pull/1331)) by @robinebers
- Persist Codex and Claude token rotation to the correct Keychain entry without losing MCP credentials ([#1317](https://github.com/robinebers/openusage/pull/1317), [#1316](https://github.com/robinebers/openusage/pull/1316)) by @robinebers
- Keep verified Claude limits on the first 429 after relaunch and count terminal sessions with multiple accounts ([#1325](https://github.com/robinebers/openusage/pull/1325), [#1299](https://github.com/robinebers/openusage/pull/1299)) by @robinebers
- Prefer structured Cursor team usage pools and bound the usage CSV export to 20s ([#1337](https://github.com/robinebers/openusage/pull/1337), [#1324](https://github.com/robinebers/openusage/pull/1324)) by @robinebers
- Keep the panel's top edge still while its height animates, and keep each screen's header and footer while switching ([#1345](https://github.com/robinebers/openusage/pull/1345), [#1346](https://github.com/robinebers/openusage/pull/1346)) by @kennnyq
- Read OpenCode 2 usage and Go credentials, and show the Session reset countdown below 1% ([#1323](https://github.com/robinebers/openusage/pull/1323), [#1340](https://github.com/robinebers/openusage/pull/1340)) by @robinebers, @hasan007-sudo
- Keep Grok local spend when team billing returns 412 ([#1272](https://github.com/robinebers/openusage/pull/1272)) by @slycrel
- Show the Ollama monthly cloud usage limit and warn when the plan response can't be read ([#1270](https://github.com/robinebers/openusage/pull/1270), [#1300](https://github.com/robinebers/openusage/pull/1300)) by @robinebers, @tduarte
- Tolerate glued shell banners and isolate process pipe drains ([#1320](https://github.com/robinebers/openusage/pull/1320), [#1318](https://github.com/robinebers/openusage/pull/1318)) by @robinebers
- Rename the update toggle to Check Automatically ([#1330](https://github.com/robinebers/openusage/pull/1330)) by @robinebers

### Chores
- Merge upstream v0.7.14 while keeping PostHog excluded from the fork by @lubomir-dlhy
- Bump actions/checkout to v7 by @dependabot[bot]

---

### Changelog
**Full Changelog**: [v0.7.15...v0.7.16](https://github.com/lubomir-dlhy/openusage/compare/v0.7.15...v0.7.16)

## v0.7.15

### New Features
- Discover Claude Swap and Codex Swap accounts with isolated usage tracking ([#1226](https://github.com/robinebers/openusage/pull/1226), [#1264](https://github.com/robinebers/openusage/pull/1264)) by @maddada
- Add Muse Spark 1.3 effort-variant pricing ([#1244](https://github.com/robinebers/openusage/pull/1244)) by @validatedev

### Bug Fixes
- Read Claude subscription plans from Anthropic's live profile ([#1262](https://github.com/robinebers/openusage/pull/1262)) by @robinebers
- Correctly attribute nested Claude workflow usage and reduce repeated session scans ([#1241](https://github.com/robinebers/openusage/pull/1241), [#1245](https://github.com/robinebers/openusage/pull/1245)) by @robinebers
- Preserve Claude usage records with missing nested model information ([#1261](https://github.com/robinebers/openusage/pull/1261)) by @robinebers
- Price Codex reserve usage at Luna rates ([#1247](https://github.com/robinebers/openusage/pull/1247)) by @robinebers
- Correct Cursor Grok Bot pricing ([#1246](https://github.com/robinebers/openusage/pull/1246)) by @robinebers
- Handle exhausted Devin weekly quotas when percentage data is omitted ([#1251](https://github.com/robinebers/openusage/pull/1251)) by @robinebers
- Reconcile upstream account changes while preserving the fork's manual accounts, custom labels, icons, colors, and account isolation by @lubomir-dlhy

### Chores
- Update Sparkle and KeyboardShortcuts dependencies by @dependabot[bot]
- Keep PostHog excluded from the fork by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.14...v0.7.15](https://github.com/lubomir-dlhy/openusage/compare/v0.7.14...v0.7.15)

## v0.7.14

### New Features
- Add opt-in Ollama Cloud usage tracking ([#1173](https://github.com/robinebers/openusage/pull/1173)) by @tduarte

### Bug Fixes
- Restore Antigravity spend from all conversation stores and improve model pricing ([#1206](https://github.com/robinebers/openusage/pull/1206)) by @Nabsku
- Read account-prefixed Claude Desktop credential caches ([#1212](https://github.com/robinebers/openusage/pull/1212)) by @robinebers
- Stop showing fabricated remaining usage on untouched meters ([#1016](https://github.com/robinebers/openusage/pull/1016)) by @robinebers
- Add GPT-6 Astra and Gemini 3.8 Flash pricing support ([#1208](https://github.com/robinebers/openusage/pull/1208), [#1211](https://github.com/robinebers/openusage/pull/1211)) by @robinebers
- Deduplicate legacy and automatically discovered Claude accounts by @lubomir-dlhy

### Chores
- Remove PostHog analytics and crash reporting by @lubomir-dlhy
- Preserve the legacy updater manifest during stable releases by @lubomir-dlhy
- Synchronize current upstream changes while preserving fork functionality by @lubomir-dlhy

### Heads-up
- The upstream PostHog update exists in merged Git history, but PostHog remains completely absent from the final dependency graph and application.

---

### Changelog
**Full Changelog**: [v0.7.13...v0.7.14](https://github.com/lubomir-dlhy/openusage/compare/v0.7.13...v0.7.14)

## v0.7.13

### New Features
- Add Grok Bot usage and match Cursor dashboard model names ([#1134](https://github.com/robinebers/openusage/pull/1134)) by @robinebers
- Add Antigravity local spend and usage history ([#1139](https://github.com/robinebers/openusage/pull/1139)) by @robinebers
- Support multiple organization-aware Claude accounts ([#1164](https://github.com/robinebers/openusage/pull/1164)) by @robinebers
- Add optional fallback pricing for unknown Codex models ([#1177](https://github.com/robinebers/openusage/pull/1177)) by @robinebers
- Include Codex OAuth usage generated through OpenCode and apply consistent Codex request pricing ([#1195](https://github.com/robinebers/openusage/pull/1195)) by @validatedev

### Bug Fixes
- Restore Grok spend history and include subagent session usage ([#1135](https://github.com/robinebers/openusage/pull/1135), [#1193](https://github.com/robinebers/openusage/pull/1193)) by @robinebers
- Smooth popover transitions and refresh launch-at-login state after returning from Settings ([#1136](https://github.com/robinebers/openusage/pull/1136)) by @robinebers
- Load Claude local spend without OAuth credentials and show Fable directly below Weekly ([#1138](https://github.com/robinebers/openusage/pull/1138), [#1141](https://github.com/robinebers/openusage/pull/1141)) by @robinebers
- Keep Codex Session enabled by default ([#1165](https://github.com/robinebers/openusage/pull/1165)) by @robinebers
- Show Claude reset countdowns for active sessions below 1% usage ([#1167](https://github.com/robinebers/openusage/pull/1167)) by @robinebers
- Bound usage-log memory and reject malformed token counts ([#1172](https://github.com/robinebers/openusage/pull/1172)) by @robinebers
- Add GLM 5.3 and Fable 5.1 pricing plus Grok Bot aliases ([#1171](https://github.com/robinebers/openusage/pull/1171), [#1197](https://github.com/robinebers/openusage/pull/1197)) by @robinebers
- Accept legacy Codex account identity metadata during usage-history sync ([#1196](https://github.com/robinebers/openusage/pull/1196)) by @robinebers
- Recognize ChatGPT Business Premium entitlement ([#1194](https://github.com/robinebers/openusage/pull/1194)) by @robinebers
- Repair obsolete menu-bar pin identifiers during settings migration ([#1179](https://github.com/robinebers/openusage/pull/1179)) by @FelixIsaac

### Refactor
- Simplify and deduplicate tests while preserving regression coverage ([#1143](https://github.com/robinebers/openusage/pull/1143), [#1163](https://github.com/robinebers/openusage/pull/1163)) by @robinebers

### Chores
- Update PostHog 3.69.6 to 3.69.12 ([#1185](https://github.com/robinebers/openusage/pull/1185)) by @dependabot[bot]
- Synchronize current upstream changes while preserving fork-specific functionality ([#8](https://github.com/lubomir-dlhy/openusage/pull/8)) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.12...v0.7.13](https://github.com/lubomir-dlhy/openusage/compare/v0.7.12...v0.7.13)

- [65324c6](https://github.com/robinebers/openusage/commit/65324c6c) feat(cursor): add Grok Bot usage and match dashboard model names (#1134) by @robinebers
- [b948107](https://github.com/robinebers/openusage/commit/b9481075) fix(grok): restore spend history from session ledgers (#1135) by @robinebers
- [505a0d8](https://github.com/robinebers/openusage/commit/505a0d89) Fix laggy screen transitions and Settings navigation (#1136) by @robinebers
- [90cf96a](https://github.com/robinebers/openusage/commit/90cf96ae) Hide Codex Session by default (#1137) by @robinebers
- [0b7653c](https://github.com/robinebers/openusage/commit/0b7653c5) fix(cursor): order metrics as Total, Cursor, Other, and Grok by @robinebers
- [251ab79](https://github.com/robinebers/openusage/commit/251ab79c) docs: changelog for v0.7.10-beta.2 by @robinebers
- [7f2b4ab](https://github.com/robinebers/openusage/commit/7f2b4ab2) fix(claude): load local spend without OAuth credentials (#1138) by @robinebers
- [1e753ac](https://github.com/robinebers/openusage/commit/1e753acd) fix(claude): show Fable directly below Weekly (#1141) by @robinebers
- [7adda61](https://github.com/robinebers/openusage/commit/7adda612) Add Antigravity local spend and usage history (#1139) by @robinebers
- [b053901](https://github.com/robinebers/openusage/commit/b053901e) Simplify test suites while preserving regression coverage (#1143) by @robinebers
- [a7f603e](https://github.com/robinebers/openusage/commit/a7f603e6) Deduplicate test fixtures and prune subsumed tests (#1163) by @robinebers
- [1c1e57f](https://github.com/robinebers/openusage/commit/1c1e57fc) fix(codex): restore Session by default (#1165) by @robinebers
- [8eeb1ce](https://github.com/robinebers/openusage/commit/8eeb1cea) Remove obsolete documentation screenshot assets (#1159) by @robinebers
- [dd8b6ac](https://github.com/robinebers/openusage/commit/dd8b6ac2) Support multiple Claude accounts (#1164) by @robinebers
- [83202dd](https://github.com/robinebers/openusage/commit/83202ddb) fix(claude): show reset countdown for sub-1% sessions instead of “Not started” (#1167) by @robinebers
- [3c7f026](https://github.com/robinebers/openusage/commit/3c7f0262) docs: changelog for v0.7.10-beta.3 by @robinebers
- [acebc45](https://github.com/robinebers/openusage/commit/acebc450) Enforce approved and assigned external contributions (#1170) by @robinebers
- [16e497d](https://github.com/robinebers/openusage/commit/16e497df) fix(pricing): add GLM 5.3 model rates (#1171) by @robinebers
- [fd3b780](https://github.com/robinebers/openusage/commit/fd3b7802) fix: bound usage log memory and guard malformed token counts (#1172) by @robinebers
- [52b35ae](https://github.com/robinebers/openusage/commit/52b35ae6) Add optional fallback pricing for Codex usage (#1177) by @robinebers
- [05c40a1](https://github.com/robinebers/openusage/commit/05c40a1d) docs: changelog for v0.7.10 by @robinebers
- [30d556d](https://github.com/robinebers/openusage/commit/30d556d8) fix(pricing): add Fable 5.1 rates and Grok bot aliases (#1197) by @robinebers
- [b15fd6c](https://github.com/robinebers/openusage/commit/b15fd6cc) fix(sync): accept legacy Codex account identity metadata (#1196) by @robinebers
- [db09426](https://github.com/robinebers/openusage/commit/db09426d) feat(codex): attribute OpenCode Codex OAuth usage and share Codex request pricing (#1195) by @validatedev
- [d5166d6](https://github.com/robinebers/openusage/commit/d5166d65) fix(codex): recognize Business Premium entitlement (#1194) by @robinebers
- [ec23a9a](https://github.com/robinebers/openusage/commit/ec23a9af) chore(deps): bump PostHog from 3.69.6 to 3.69.12 (#1185) by @dependabot[bot]
- [17b0b26](https://github.com/robinebers/openusage/commit/17b0b266) fix(settings): remap dead menu-bar pin IDs on upgrade (#1179) by @FelixIsaac
- [bb94841](https://github.com/robinebers/openusage/commit/bb94841f) fix(grok): include subagent session usage (#1193) by @robinebers
- [3dcdc4b](https://github.com/lubomir-dlhy/openusage/commit/3dcdc4b2) merge upstream/main (bb94841) preserving fork features by @lubomir-dlhy
- [bed48b6](https://github.com/lubomir-dlhy/openusage/commit/bed48b66) Merge pull request #8 from lubomir-dlhy/chore/upstream-sync by @lubomir-dlhy

## v0.7.12

### New Features
- Add account-first identity, account discovery, and isolated multi-account support for Claude ([#1026](https://github.com/robinebers/openusage/pull/1026), [#1027](https://github.com/robinebers/openusage/pull/1027), [#1030](https://github.com/robinebers/openusage/pull/1030), [#1031](https://github.com/robinebers/openusage/pull/1031)) by @robinebers
- Add Reset All Settings with confirmation ([#1033](https://github.com/robinebers/openusage/pull/1033)) by @ricardoakrug
- Add Reduce Animations support ([#1019](https://github.com/robinebers/openusage/pull/1019)) by @davidarny
- Switch OpenCode Go meters to the official usage API ([#1097](https://github.com/robinebers/openusage/pull/1097)) by @robinebers
- Add and update pricing for Codex auto-review, Claude Opus 5, Cursor Router, Kimi K3, Grok 4.6, Gemini 3.7 Flash, GPT-5.6, and Daybreak Blue ([#1085](https://github.com/robinebers/openusage/pull/1085), [#1050](https://github.com/robinebers/openusage/pull/1050), [#1087](https://github.com/robinebers/openusage/pull/1087), [#1101](https://github.com/robinebers/openusage/pull/1101), [#1093](https://github.com/robinebers/openusage/pull/1093), [#1112](https://github.com/robinebers/openusage/pull/1112), [#1125](https://github.com/robinebers/openusage/pull/1125)) by @validatedev and @robinebers

### Bug Fixes
- Read Claude's current subscription tier from its profile instead of stale Keychain metadata, caching the result for one hour per login by @lubomir-dlhy
- Remove estimated Codex web, desktop, and cloud-exec token usage; spend and trends now use exact local log data only by @lubomir-dlhy
- Add a 30-second provider refresh timeout to prevent an infinite spinner ([#1059](https://github.com/robinebers/openusage/pull/1059)) by @manelpb
- Support Z.ai credit quota limits ([#1105](https://github.com/robinebers/openusage/pull/1105)) by @davidarny
- Show Copilot personal credits on organization-managed seats ([#1108](https://github.com/robinebers/openusage/pull/1108)) by @robinebers
- Use current-window spend for OpenRouter Key Limit ([#1109](https://github.com/robinebers/openusage/pull/1109)) by @robinebers
- Avoid unnecessary status-item updates and reduce scrolling overhead ([#1110](https://github.com/robinebers/openusage/pull/1110), [#1111](https://github.com/robinebers/openusage/pull/1111)) by @robinebers and @davidarny
- Keep the daily active ping enabled when optional analytics are disabled ([#1116](https://github.com/robinebers/openusage/pull/1116)) by @robinebers
- Preserve fork-specific multi-account and visualization features while synchronizing current upstream changes by @lubomir-dlhy

### Chores
- Update Sparkle to 2.9.6 and PostHog to 3.69.6 ([#1128](https://github.com/robinebers/openusage/pull/1128), [#1127](https://github.com/robinebers/openusage/pull/1127)) by @dependabot[bot]
- Update the stale-action workflow from version 10 to 11 ([#1069](https://github.com/robinebers/openusage/pull/1069)) by @dependabot[bot]

---

### Changelog
**Full Changelog**: [v0.7.11...v0.7.12](https://github.com/lubomir-dlhy/openusage/compare/v0.7.11...v0.7.12)

- [d785f7e](https://github.com/robinebers/openusage/commit/d785f7e8b85669e840ecb5363443dfbf1a107806) Account-first Phase 0: shell-environment snapshot + the plan (#1026) by @robinebers
- [7723025](https://github.com/robinebers/openusage/commit/7723025777716bcc3326cea22c890b3f706deb0a) Account-first Phase 1: account registry, default identity, cache stamp, plain-matching CLI/API (#1027) by @robinebers
- [29253f4](https://github.com/robinebers/openusage/commit/29253f4f3e0b714a85c206bf5b95e1164e7de299) docs: changelog for v0.7.7-beta.1 by @robinebers
- [842feae](https://github.com/robinebers/openusage/commit/842feae4e48337749e94946a6c6d714b6cfb97ba) Account-first Phase 2: Claude multi-account from custom config dirs (#1030) by @robinebers
- [9d2bf09](https://github.com/robinebers/openusage/commit/9d2bf09f10e21f769494a525a9d65c84d7aeb1df) Account-first Phase 2b: one name resolver for card titles (#1031) by @robinebers
- [b99c13c](https://github.com/lubomir-dlhy/openusage/commit/b99c13ca4aeb7ebb3842c31718271d1f20428ae8) merge upstream/main (conflicts resolved in follow-up) by @github-actions[bot]
- [2e56654](https://github.com/lubomir-dlhy/openusage/commit/2e56654f5b9acca65e3baed9ab12f9bd13ffa827) fix(sync): resolve upstream account conflicts by @lubomir-dlhy
- [444cdb0](https://github.com/lubomir-dlhy/openusage/commit/444cdb01096e5ada75e18d7aace1d7ea56998788) Merge pull request #7 from chore/upstream-sync by @github-actions[bot]
- [b5d6b47](https://github.com/robinebers/openusage/commit/b5d6b47c566f51446a6dfb36921df6cee802f14f) chore(deps): bump actions/stale from 10 to 11 (#1069) by @dependabot[bot]
- [366c89a](https://github.com/robinebers/openusage/commit/366c89a6b99d3e4b8770e4e8054ed51220136045) Track Codex auto-review separately from pricing model (#1085) by @validatedev
- [a20d4b8](https://github.com/robinebers/openusage/commit/a20d4b8da0e6fd2ab935e8e49760f6b76a371654) Price Claude Opus 5 in the pricing supplement (#1050) by @validatedev
- [8a4dc73](https://github.com/robinebers/openusage/commit/8a4dc73f8b2634138972a73ec30ad1c8eb3a1461) chore(deps): bump Sparkle from 2.9.4 to 2.9.5 (#1082) by @dependabot[bot]
- [72ba5da](https://github.com/robinebers/openusage/commit/72ba5dad15dbca5a42e8db56a8bff70b28c0b343) chore(deps): bump PostHog from 3.64.5 to 3.69.0 (#1083) by @dependabot[bot]
- [bd2f1d6](https://github.com/robinebers/openusage/commit/bd2f1d6b5be14efd1072a34364444a7bbabcd95f) feat(settings): add Reset All Settings with confirmation (#1033) by @ricardoakrug
- [0cc04e0](https://github.com/robinebers/openusage/commit/0cc04e018c92a81e2c6dea05477f6b74026fe41b) Add Reduce Animations support (#1019) by @davidarny
- [404a97c](https://github.com/robinebers/openusage/commit/404a97c8ac9b7297068b2b57c693f11453be9414) Price Kimi K3 and Cursor Router rows (#1087) by @robinebers
- [ccfcc85](https://github.com/robinebers/openusage/commit/ccfcc8501aa2cdb4649355fc20f216dfb91a2f3d) Use the newer cached or bundled pricing supplement (#1089) by @robinebers
- [cd3dec0](https://github.com/robinebers/openusage/commit/cd3dec05042bdff7587ff20353488628530f8711) Revert upstream Account-first Phase 2 and 2b ahead of release (#1090) by @robinebers
- [487cc8f](https://github.com/robinebers/openusage/commit/487cc8f19a9a28676f6924aafa48dee79ad7a7f6) docs: changelog for v0.7.8 by @robinebers
- [e9e8a77](https://github.com/robinebers/openusage/commit/e9e8a77c6d663f2cce53b9d2aacc685f33dd9eb8) feat(pricing): price Cursor Grok 4.6 and correct Grok 4.5 Fast output (#1101) by @robinebers
- [064819b](https://github.com/robinebers/openusage/commit/064819bf582a444d163d878e57967d4620d3b0d5) feat(opencode): switch Go meters to the official usage API (#1097) by @robinebers
- [e171fd7](https://github.com/robinebers/openusage/commit/e171fd75af15d1b945dfc6ba9df8918905b9cd66) Add Daybreak Blue model pricing (#1093) by @validatedev
- [0d66c03](https://github.com/robinebers/openusage/commit/0d66c03306f2bd333c5062c01d66545bfb468fe9) docs: changelog for v0.7.9 by @robinebers
- [b2af5eb](https://github.com/robinebers/openusage/commit/b2af5ebdbe9362b34a03ab86d22a0361f484389e) fix(pricing): accept dashed grok-4-6 CSV slugs (#1103) by @robinebers
- [d989c4a](https://github.com/robinebers/openusage/commit/d989c4a4c48678d9ea83013e588599a99ad168db) fix: support Z.ai credit quota limits (#1105) by @davidarny
- [57053e2](https://github.com/robinebers/openusage/commit/57053e265f7c68b9b26c8e97e35a89e09148d368) fix: improve translucent card scroll performance (#1106) by @davidarny
- [dc2d3cb](https://github.com/robinebers/openusage/commit/dc2d3cb5812f432902d7e1b79caf2c64f8d0a66a) fix(openrouter): use current-window spend for Key Limit (#1109) by @robinebers
- [86b5af4](https://github.com/robinebers/openusage/commit/86b5af40ec9d54b3e793b526f576104e61692d5a) fix: skip status-item apply when the strip image is unchanged (#1110) by @robinebers
- [41d1bd1](https://github.com/robinebers/openusage/commit/41d1bd1754d3d972e62b4d931179afd7bf620beb) fix(copilot): show personal credits on org-managed seats (#1108) by @robinebers
- [af99b68](https://github.com/robinebers/openusage/commit/af99b6812f2eb34845a95ef538ce1ee9c996a16f) fix: add 30s provider-refresh timeout (#1059) by @manelpb
- [feb1de9](https://github.com/robinebers/openusage/commit/feb1de926c63f89740f9c69145a2cc2807c77420) fix(pricing): price Gemini 3.7 Flash slugs and refresh GPT-5.6 rates (#1112) by @robinebers
- [e89d2e8](https://github.com/robinebers/openusage/commit/e89d2e8842bd0b9355647adb213bf5f1ade39dd6) docs: changelog for v0.7.10-beta.1 by @robinebers
- [70acd4f](https://github.com/robinebers/openusage/commit/70acd4f4e9cc79951d83f416295e22ef43b9696b) fix(pricing): alias grok-proxy to Grok Build (#1123) by @robinebers
- [99c2a6d](https://github.com/robinebers/openusage/commit/99c2a6d1652e2560d6eba03abbad1c0069a17d8f) fix(codex): price codex-auto-review as GPT-5.6 Luna (#1125) by @validatedev
- [8887f96](https://github.com/robinebers/openusage/commit/8887f9619cee9e5702614c7af1a06adb5346dde5) chore(deps): bump PostHog from 3.69.0 to 3.69.6 (#1127) by @dependabot[bot]
- [fa48600](https://github.com/robinebers/openusage/commit/fa4860091e82ce073b5a6d938c9297bae33fdb9a) chore(deps): bump Sparkle from 2.9.5 to 2.9.6 (#1128) by @dependabot[bot]
- [35cc226](https://github.com/robinebers/openusage/commit/35cc2260a0cced44e087bf472dc4ad09e17be09e) Keep daily active ping on when extra analytics are off (#1116) by @robinebers
- [2270d5f](https://github.com/robinebers/openusage/commit/2270d5fbfef1eddbff9a28500e60e0261d784088) perf: reduce scrolling update overhead (#1111) by @davidarny
- [6bc451d](https://github.com/lubomir-dlhy/openusage/commit/6bc451d044dad14aa7e2896caf1c347fcaa49da3) Merge current upstream while preserving fork features by @lubomir-dlhy
- [2c5ff1f](https://github.com/lubomir-dlhy/openusage/commit/2c5ff1f46f04f4fc16a2c475635a3eb980472535) Fix stale Claude subscription tier by @lubomir-dlhy
- [c7fb243](https://github.com/lubomir-dlhy/openusage/commit/c7fb2430a93ab7b466102b109a8cb096c5a1aaea) Remove estimated Codex cloud usage by @lubomir-dlhy
- [cbf853f](https://github.com/lubomir-dlhy/openusage/commit/cbf853ff1cdebb684a6e8b6a3b77ebe2b440a395) Cache Claude profile plan for one hour by @lubomir-dlhy

## v0.7.11

Syncs the fork with upstream OpenUsage v0.7.6 (plus newer upstream fixes), keeping all fork features — multi-account providers, per-account charts, and ChatGPT cloud analytics — intact.

### New Features
- **iCloud usage sync (opt-in):** sync your machine-local daily usage history privately between your Macs via iCloud Drive by @robinebers *(see Heads-up below)*
- **One-shot CLI:** a bundled `openusage` command reads your limits as stable JSON through the same five-minute cache — the menu-bar app doesn't need to be running (`openusage --force` bypasses freshness) by @robinebers
- **pi coding agent usage:** Codex and Claude usage that happened inside [pi](https://github.com/earendil-works/pi) is folded into the same spend tiles and Usage Trend by @jal-co
- **Claude Desktop login:** the Claude card can read the Desktop app's login when no usable CLI login exists (default account only) by @robinebers
- **Cursor Enterprise:** included and on-demand usage now shows for enterprise/team accounts by @iicdii
- **Screen-share privacy:** optionally hide menu-bar usage numbers while your screen is shared or recorded by @robinebers
- **Faster refreshes:** parsed local usage logs are cached across launches, so scans only parse changed files by @robinebers

### Bug Fixes
- **Codex spend inflation fixed:** subagent/forked session replay logs no longer multiply token counts (~20x on heavy subagent use) by @robinebers
- **Sharper cost estimates:** long-context rates above 272k input tokens, published cache-read discounts, and per-session fast-tier pricing from rollout logs (instead of the current `config.toml`) by @robinebers
- **Menu bar:** the icon closes the panel again on second click when the menu bar sits at the top of the screen; the Sparkle update window activates properly by @robinebers
- **Symlinked log directories** are followed when scanning local usage by @robinebers
- **Pricing:** `cursor-grok-4.5` usage slugs and the `xhigh` effort suffix on Grok 4.5 aliases are recognized by @robinebers

### Heads-up
- iCloud Sync appears in Settings but reports itself unavailable in this build: fork releases are signed without iCloud entitlements until an iCloud container + provisioning profile exist under the fork's Apple Developer team.

---

### Changelog
**Full Changelog**: [v0.7.10...v0.7.11](https://github.com/lubomir-dlhy/openusage/compare/v0.7.10...v0.7.11)

## v0.7.10

### New Features
- **Codex spend tiles now cover all surfaces:** Today / Yesterday / Last 30 Days fold in your Codex desktop-app / web / cloud-task usage, estimated from ChatGPT's cloud analytics and priced at your local logs' blended rate — the hover breakdown shows the estimated share as its own "ChatGPT Cloud" row by @lubomir-dlhy

### Bug Fixes
- **Weekly-only plans show the right meter:** Codex rate-limit meters now match each reported window by its duration, so a plan with a single weekly limit reads "Weekly" instead of a mislabeled "Session" with a 6-day reset (same for Spark) by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.9...v0.7.10](https://github.com/lubomir-dlhy/openusage/compare/v0.7.9...v0.7.10)

## v0.7.9

### New Features
- **Codex Usage Trend now covers all surfaces:** each day folds in an estimate of your desktop-app / web / cloud-task usage from ChatGPT's analytics, calibrated against your local CLI logs — hover a day to see the measured local and estimated cloud halves by @lubomir-dlhy
- **Per-account chart colors:** assign a color to any account in Settings (ten swatches + Automatic); the Total Spend ring and legend follow it. Panel is slightly wider and the ring smaller so long account labels fit without truncating by @lubomir-dlhy
- **OpenCode provider:** Zen / Go usage tracked from local logs by @robinebers
- **Codex reset-credit claiming:** a "Use" button in the Rate Limit Resets popover claims a reset credit directly (animated, idempotent, hardened against double-spend) by @robinebers

### Bug Fixes
- Claude usage cache is isolated per login, credential files are written private (0600), and OAuth form values are correctly encoded by @robinebers
- Malformed inputs are rejected at the boundaries: Z.ai quotas, Cursor usage exports, JSON booleans in numeric fields, BOM-prefixed credentials by @robinebers
- Antigravity cache is purged when a logout is detected by @robinebers
- Options menu glass reinforced in transparent mode by @validatedev
- Long account labels wrap in the Total Spend legend by @lubomir-dlhy

### Chores
- Price lists refresh hourly instead of daily by @robinebers
- Dependency bumps (PostHog 3.64.5, Pages actions) by @dependabot

---

### Changelog
**Full Changelog**: [v0.7.8...v0.7.9](https://github.com/lubomir-dlhy/openusage/compare/v0.7.8...v0.7.9)

## v0.7.8

### New Features
- **GPT-5.6 family pricing (Sol / Terra / Luna):** spend tiles now price OpenAI's new GPT-5.6 models — refreshed catalog snapshots, supplement entries, effort-suffix aliases (incl. Sol's Ultra mode), and Cursor fast mode at the published 2x rate by @lubomir-dlhy (upstream groundwork by @robinebers)
- **Total Spend card:** cross-provider spend ring with brand colors, morphing sectors, a Cost / Tokens / Cost-per-MTok menu, and a settings toggle by @robinebers
- Codex "Rate Limit Resets" hover popover with per-credit expiries (replaces the tooltip) by @robinebers

### Bug Fixes
- Repair main after the upstream sync: resolve conflict markers committed by the sync merge, keeping fork multi-account features on top of upstream's panel/layout refactors by @lubomir-dlhy
- Show Codex usage percentages exactly as reported; keep near-empty pacing calm by @robinebers
- Claude: prefer profile-scoped login over an inference-only env token for live usage by @joshuavial
- Single-instance detection no longer trusts the stale LaunchServices snapshot (#874) by @xuing
- Remove the legacy Tauri autostart LaunchAgent on launch by @robinebers
- Request-wide long-context pricing fix; Cursor spend marked as estimated by @robinebers
- Claude Sonnet 5 spend follows Anthropic's introductory rate ($2/$10 per MTok through Aug 31) by @lubomir-dlhy

### Refactor
- Popover/panel internals split into focused components (height controller, outside-click monitor, footer/top bar, layout persistence) by @robinebers

### Chores
- Unwedge the 6-hourly upstream-sync workflow by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.7...v0.7.8](https://github.com/lubomir-dlhy/openusage/compare/v0.7.7...v0.7.8)

## v0.7.7

### New Features
- **Compact density redesign:** denser meters — label + value/reset on one line with a **full-width progress bar** beneath it — plus a shorter reset countdown ("2d 15h"). No-data rows are hidden (an all-idle provider still shows a single "No data" row instead of a blank card). Regular density is unchanged by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.6...v0.7.7](https://github.com/lubomir-dlhy/openusage/compare/v0.7.6...v0.7.7)

## v0.7.6

### New Features
- Compact density now hides no-data rows (e.g. "Extra Usage — No data", empty spend tiles) to fit more on screen — meters that carry a value, including a fresh "Not started" window, still show. Regular density is unchanged by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.5...v0.7.6](https://github.com/lubomir-dlhy/openusage/compare/v0.7.5...v0.7.6)

## v0.7.5

### New Features
- Show Claude's **Fable** weekly limit by default — the model-scoped weekly meter (below the expand caret) was mapped from the usage API but wasn't enabled out of the box by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.4...v0.7.5](https://github.com/lubomir-dlhy/openusage/compare/v0.7.4...v0.7.5)

## v0.7.4

### Bug Fixes
- Multi-account: each Claude account's spend tiles (Today / Yesterday / Last 30 Days and Usage Trend) now read that account's own config dir, instead of every account showing the default profile's usage by @lubomir-dlhy

### Chores
- Sync upstream every 6 hours (was weekly) and add a fork-vs-upstream status report workflow by @lubomir-dlhy
- Serve GitHub Pages from the `gh-pages` branch with a landing page; drop upstream's Actions-based Pages deploy by @lubomir-dlhy

---

### Changelog
**Full Changelog**: [v0.7.3...v0.7.4](https://github.com/lubomir-dlhy/openusage/compare/v0.7.3...v0.7.4)

## v0.7.3

### New Features
- Native log scanners and dynamic model pricing; drop ccusage ([#827](https://github.com/robinebers/openusage/pull/827)) by @robinebers
- Fresh installs start with detected providers and a welcome card ([#830](https://github.com/robinebers/openusage/pull/830)) by @robinebers
- Credential-detect providers added by updates; unify installs on enabled-list mode ([#838](https://github.com/robinebers/openusage/pull/838)) by @robinebers
- Copilot org-level AI credit usage for org-managed Business/Enterprise seats ([#843](https://github.com/robinebers/openusage/pull/843)) by @robinebers
- In-popover update banner and Sparkle 2.9.4 focus fix ([#842](https://github.com/robinebers/openusage/pull/842)) by @robinebers
- Replace footer split button with a single Options menu ([#841](https://github.com/robinebers/openusage/pull/841)) by @robinebers
- Include Cowork session logs in Claude local spend tiles ([#845](https://github.com/robinebers/openusage/pull/845)) by @robinebers
- Per-model spend breakdown when hovering Today / Yesterday / Last 30 Days rows ([#850](https://github.com/robinebers/openusage/pull/850)) by @robinebers
- Reset All re-detects installed tools ([#853](https://github.com/robinebers/openusage/pull/853)) by @robinebers
- Codex status dot for reset-credit expiry ([#854](https://github.com/robinebers/openusage/pull/854)) by @robinebers
- Grok weekly shared-pool meter from the credits config by @validatedev

### Bug Fixes
- Opus 4.7/4.8 fast-mode rates match Cursor's published pricing ([#835](https://github.com/robinebers/openusage/pull/835)) by @robinebers
- Claude: explain CLI login when only the desktop app is signed in ([#828](https://github.com/robinebers/openusage/pull/828)) by @robinebers
- Copilot: keep probing other orgs when one org's billing has an outage ([#843](https://github.com/robinebers/openusage/pull/843)) by @robinebers
- Copilot: don't let a placeholder Extra Usage row block the org billing lookup ([#844](https://github.com/robinebers/openusage/pull/844)) by @robinebers
- Open the popover when a pace notification is tapped ([#840](https://github.com/robinebers/openusage/pull/840)) by @robinebers
- Claude: surface rate-limited state as a header warning instead of a silent blank ([#849](https://github.com/robinebers/openusage/pull/849)) by @robinebers
- Exclude unpriceable usage from every displayed spend total ([#853](https://github.com/robinebers/openusage/pull/853)) by @robinebers
- Model breakdown opens only from the value column; breakdown percentages always sum to 100 ([#850](https://github.com/robinebers/openusage/pull/850)) by @robinebers
- Grok: reject protobuf varints whose 10th byte overflows 64 bits by @validatedev

### Refactor
- Grok: read weekly pool from the CLI JSON credits endpoint and drop the legacy monthly meter by @robinebers
- Copilot: default both org billing metrics below the expand caret ([#843](https://github.com/robinebers/openusage/pull/843)) by @robinebers

### Chores
- Automated upstream-sync workflow: weekly + on-demand PRs merging `robinebers/openusage@main` into `main`, preserving the fork's customizations by @lubomir-dlhy
- Bump PostHog iOS and actions/checkout ([#848](https://github.com/robinebers/openusage/pull/848), [#847](https://github.com/robinebers/openusage/pull/847)) by @app/dependabot
- Trigger Pages deploy from Release and pricing-supplement workflow completion by @robinebers
- Split GrokProviderTests into per-class files by @validatedev

---

### Changelog
**Full Changelog**: [v0.7.2...v0.7.3](https://github.com/robinebers/openusage/compare/v0.7.2...v0.7.3)

- [68cc5c6](https://github.com/robinebers/openusage/commit/68cc5c6f712bda45490a16469119fcaab5256896) feat(spend): native log scanners + dynamic model pricing, drop ccusage by @robinebers
- [be66c05](https://github.com/robinebers/openusage/commit/be66c0510eb3b4e7f66c5ab06a1ba0863988a7a7) fix(claude): explain CLI login when only the desktop app is signed in by @robinebers
- [5ea794a](https://github.com/robinebers/openusage/commit/5ea794a75d7a975c9f2cb7a3ef54dde0607ee13f) fix(claude): only show desktop-app hint when no CLI credentials are stored by @robinebers
- [7aeead1](https://github.com/robinebers/openusage/commit/7aeead1ca9e0615289b3e43bef3c5a594aa539b3) docs: add pricing-update skill for syncing the pricing supplement by @robinebers
- [59008dd](https://github.com/robinebers/openusage/commit/59008dddc2758f76df1d1a8c5ed4f4f170b49bcb) feat(onboarding): fresh installs start with detected providers + welcome card by @robinebers
- [e26b1c8](https://github.com/robinebers/openusage/commit/e26b1c83554933d86d585c9a4d2676a5a4cfcfa1) fix(tests): repair desktop-app-hint test broken by ccusage removal on main by @robinebers
- [4fe8d17](https://github.com/robinebers/openusage/commit/4fe8d17a43a0dd8880a2311f6e8b4b5e73a1543c) fix(tests): port #828's desktop-app test off the removed CcusageRunner by @robinebers
- [3c5882a](https://github.com/robinebers/openusage/commit/3c5882abb9a23cc85e7776395f0fd0130061c7ec) fix(pricing): override Opus 4.7/4.8 fast-mode rates with Cursor's published pricing by @robinebers
- [8904e73](https://github.com/robinebers/openusage/commit/8904e73206e8a6d2af8a8f2f95205de99beb06bb) docs: changelog for v0.7.3-beta.1 by @robinebers
- [1b077d1](https://github.com/robinebers/openusage/commit/1b077d18b30f2cbbda2787735bb23020218e891e) feat(providers): credential-detect providers added by updates; unify installs on enabled-list mode by @robinebers
- [224c987](https://github.com/robinebers/openusage/commit/224c987c442a3d87ff14b4366835f7c683727dd4) Open the popover when a pace notification is tapped. by @robinebers
- [db821dd](https://github.com/robinebers/openusage/commit/db821dd2191e94a9a9443adf8af5bc41b21d0948) feat(ui): replace footer split button with a single Options menu by @robinebers
- [7cf5645](https://github.com/robinebers/openusage/commit/7cf564507738c4e4af06d6243e11a5c733dffc0c) feat(updates): in-popover update banner + Sparkle 2.9.4 focus fix by @robinebers
- [8b567ae](https://github.com/robinebers/openusage/commit/8b567aeeb8f53d094dba8af79711e3eaff7679dc) feat(copilot): show org-level AI credit usage for org-managed Business/Enterprise seats by @robinebers
- [1171895](https://github.com/robinebers/openusage/commit/1171895a30ea2a5764ad6a9c65dbd8cd305b17b2) refactor(copilot): default both org billing metrics below the expand caret by @robinebers
- [b15a47e](https://github.com/robinebers/openusage/commit/b15a47ed6df02a5ce6eb0672ed5ffc5aac65e702) fix(copilot): keep probing other orgs when one org's billing has an outage by @robinebers
- [2d275d5](https://github.com/robinebers/openusage/commit/2d275d564c6abea4b16071184ecc60b9ba04c878) docs: changelog for v0.7.3-beta.2 by @robinebers
- [9709169](https://github.com/robinebers/openusage/commit/9709169108004785d34b7d5ecc1cccfd6fd2d8e2) fix(copilot): don't let a placeholder Extra Usage row block the org billing lookup by @robinebers
- [e30769d](https://github.com/robinebers/openusage/commit/e30769d31d18ba967e4cd1dc57e7aebf0039ff69) docs: changelog for v0.7.3-beta.3 by @robinebers
- [9fa1923](https://github.com/robinebers/openusage/commit/9fa1923113de6205af83c7dd412ad07ccd77dc9b) chore(deps): bump actions/checkout from 4 to 7 (#847) by @app/dependabot
- [0b8c39f](https://github.com/robinebers/openusage/commit/0b8c39f1ffeb61015f5deb6b91121d9083878c97) chore(deps): bump github.com/posthog/posthog-ios from 3.62.0 to 3.64.1 (#848) by @app/dependabot
- [5936841](https://github.com/robinebers/openusage/commit/5936841f0dc9a278dd46329082008ccf272b978c) fix(claude): surface rate-limited state as a header warning instead of a silent blank (#849) by @robinebers
- [c8f3097](https://github.com/robinebers/openusage/commit/c8f30971419bf19bce6c7a7a711c72b087beb24a) docs: changelog for v0.7.3-beta.4 by @robinebers
- [2366bb3](https://github.com/robinebers/openusage/commit/2366bb3cd8d81d4f6efebb87925c935fc7b61a84) docs(skills): update Pages stall guidance for the Actions-based deploy by @robinebers
- [daccf05](https://github.com/robinebers/openusage/commit/daccf05a3d048e8fa4e9db0c2f96eff56f823f1d) feat(claude): include Cowork session logs in the local spend tiles (#845) by @robinebers
- [722e808](https://github.com/robinebers/openusage/commit/722e808b20a48288d3f57131195c58e2c6b2e751) docs: changelog for v0.7.3-beta.5 by @robinebers
- [4566101](https://github.com/robinebers/openusage/commit/4566101ba130f1fbf30f8b43126f87daa56412f7) ci: trigger Pages deploy from Release/pricing-supplement completion by @robinebers
- [c11f0d5](https://github.com/robinebers/openusage/commit/c11f0d578103b560dfbb8c6baf7ccc71fc43fba4) feat(dashboard): per-model spend breakdown on spend-row hover by @robinebers
- [5ea4ba4](https://github.com/robinebers/openusage/commit/5ea4ba4f059d30b50ce31852339e6d1e55cdb08c) style(dashboard): center the source-note footer in the breakdown and trend popovers by @robinebers
- [0d03230](https://github.com/robinebers/openusage/commit/0d03230e3d5d9214e0a84addd15804a21f013565) fix(dashboard): breakdown percentages always total 100; share the popover footer by @robinebers
- [f5f57ae](https://github.com/robinebers/openusage/commit/f5f57ae07085f80482f1f6ff0093ba4e3fc5c566) style(dashboard): one source-note string per provider across both popovers by @robinebers
- [1917874](https://github.com/robinebers/openusage/commit/191787453f507fb6170f94ba3cdaca1e6fa3c03a) docs: research notes behind the model breakdown hover design by @robinebers
- [9bbe86f](https://github.com/robinebers/openusage/commit/9bbe86fbfc37c195fa1e049bfc4c5bf6c6b2b5b4) fix(dashboard): trigger the model breakdown only on the value column by @robinebers
- [45b05c6](https://github.com/robinebers/openusage/commit/45b05c69ce2a31b6d8747b385ec9355ab17bbc3e) feat(customize): Reset All re-runs installed-tool detection by @robinebers
- [d3459af](https://github.com/robinebers/openusage/commit/d3459af2c1316e779de5815f7db26395ab3d4786) fix(spend): exclude unpriceable usage from every displayed total by @robinebers
- [88aa423](https://github.com/robinebers/openusage/commit/88aa423995b98f701ca294abda89eb91729106f9) feat(codex): status dot for reset-credit expiry by @robinebers
- [7462c08](https://github.com/robinebers/openusage/commit/7462c087774ca85714362d81e9426a7b7cacdaeb) docs: changelog for v0.7.3-beta.6 by @robinebers
- [88efe734](https://github.com/robinebers/openusage/commit/88efe73492c0c7416c25d907631a8c5dd81cb265) test(grok): split GrokProviderTests into per-class files by @validatedev
- [d94b5fb](https://github.com/robinebers/openusage/commit/d94b5fbb1b7bb8e6ccb34821ede33166c5931bc3) feat(grok): weekly shared-pool meter via the gRPC-web credits config by @validatedev
- [9b1357f](https://github.com/robinebers/openusage/commit/9b1357fbb30f9076a7c42c20cec69cf4537825e8) fix(grok): reject varints whose 10th byte overflows 64 bits by @validatedev
- [5fcb431](https://github.com/robinebers/openusage/commit/5fcb431225e62cb8db365b04fd63aa027507c146) refactor(grok): fetch weekly pool via the CLI's JSON credits endpoint, drop legacy monthly meter by @robinebers

## v0.7.3-beta.6

### New Features
- Per-model spend breakdown when hovering the Today / Yesterday / Last 30 Days rows ([#850](https://github.com/robinebers/openusage/pull/850)) by @robinebers
- Reset All re-detects installed tools ([#853](https://github.com/robinebers/openusage/pull/853)) by @robinebers
- Codex status dot for reset-credit expiry ([#854](https://github.com/robinebers/openusage/pull/854)) by @robinebers

### Bug Fixes
- Exclude unpriceable usage from every displayed spend total ([#853](https://github.com/robinebers/openusage/pull/853)) by @robinebers
- Model breakdown opens only from the value column; breakdown percentages always sum to 100 ([#850](https://github.com/robinebers/openusage/pull/850)) by @robinebers

### Chores
- Trigger Pages deploy from Release and pricing-supplement workflow completion by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.3-beta.5...v0.7.3-beta.6](https://github.com/robinebers/openusage/compare/v0.7.3-beta.5...v0.7.3-beta.6)

- [88aa423](https://github.com/robinebers/openusage/commit/88aa423995b98f701ca294abda89eb91729106f9) feat(codex): status dot for reset-credit expiry by @robinebers
- [d3459af](https://github.com/robinebers/openusage/commit/d3459af2c1316e779de5815f7db26395ab3d4786) fix(spend): exclude unpriceable usage from every displayed total by @robinebers
- [45b05c6](https://github.com/robinebers/openusage/commit/45b05c69ce2a31b6d8747b385ec9355ab17bbc3e) feat(customize): Reset All re-runs installed-tool detection by @robinebers
- [9bbe86f](https://github.com/robinebers/openusage/commit/9bbe86fbfc37c195fa1e049bfc4c5bf6c6b2b5b4) fix(dashboard): trigger the model breakdown only on the value column by @robinebers
- [1917874](https://github.com/robinebers/openusage/commit/191787453f507fb6170f94ba3cdaca1e6fa3c03a) docs: research notes behind the model breakdown hover design by @robinebers
- [f5f57ae](https://github.com/robinebers/openusage/commit/f5f57ae07085f80482f1f6ff0093ba4e3fc5c566) style(dashboard): one source-note string per provider across both popovers by @robinebers
- [0d03230](https://github.com/robinebers/openusage/commit/0d03230e3d5d9214e0a84addd15804a21f013565) fix(dashboard): breakdown percentages always total 100; share the popover footer by @robinebers
- [5ea4ba4](https://github.com/robinebers/openusage/commit/5ea4ba4f059d30b50ce31852339e6d1e55cdb08c) style(dashboard): center the source-note footer in the breakdown and trend popovers by @robinebers
- [c11f0d5](https://github.com/robinebers/openusage/commit/c11f0d578103b560dfbb8c6baf7ccc71fc43fba4) feat(dashboard): per-model spend breakdown on spend-row hover by @robinebers
- [4566101](https://github.com/robinebers/openusage/commit/4566101ba130f1fbf30f8b43126f87daa56412f7) ci: trigger Pages deploy from Release/pricing-supplement completion by @robinebers

## v0.7.3-beta.5

### New Features
- Include Cowork session logs in the Claude local spend tiles ([#845](https://github.com/robinebers/openusage/pull/845)) by @robinebers

### Chores
- Update skills' Pages stall guidance for the Actions-based deploy by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.3-beta.4...v0.7.3-beta.5](https://github.com/robinebers/openusage/compare/v0.7.3-beta.4...v0.7.3-beta.5)

- [daccf05](https://github.com/robinebers/openusage/commit/daccf05a3d048e8fa4e9db0c2f96eff56f823f1d) feat(claude): include Cowork session logs in the local spend tiles (#845) by @robinebers
- [2366bb3](https://github.com/robinebers/openusage/commit/2366bb3cd8d81d4f6efebb87925c935fc7b61a84) docs(skills): update Pages stall guidance for the Actions-based deploy by @robinebers

## v0.7.3-beta.4

### Bug Fixes
- fix(claude): surface rate-limited state as a header warning instead of a silent blank ([#849](https://github.com/robinebers/openusage/pull/849)) by @robinebers

### Chores
- chore(deps): bump github.com/posthog/posthog-ios from 3.62.0 to 3.64.1 ([#848](https://github.com/robinebers/openusage/pull/848)) by @app/dependabot
- chore(deps): bump actions/checkout from 4 to 7 ([#847](https://github.com/robinebers/openusage/pull/847)) by @app/dependabot

---

### Changelog
**Full Changelog**: [v0.7.3-beta.3...v0.7.3-beta.4](https://github.com/robinebers/openusage/compare/v0.7.3-beta.3...v0.7.3-beta.4)

- [5936841](https://github.com/robinebers/openusage/commit/5936841f0dc9a278dd46329082008ccf272b978c) fix(claude): surface rate-limited state as a header warning instead of a silent blank by @robinebers
- [0b8c39f](https://github.com/robinebers/openusage/commit/0b8c39f1ffeb61015f5deb6b91121d9083878c97) chore(deps): bump github.com/posthog/posthog-ios from 3.62.0 to 3.64.1 by @app/dependabot
- [9fa1923](https://github.com/robinebers/openusage/commit/9fa1923113de6205af83c7dd412ad07ccd77dc9b) chore(deps): bump actions/checkout from 4 to 7 by @app/dependabot

## v0.7.3-beta.3

### Bug Fixes
- fix(copilot): don't let a placeholder Extra Usage row block the org billing lookup ([#844](https://github.com/robinebers/openusage/pull/844)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.3-beta.2...v0.7.3-beta.3](https://github.com/robinebers/openusage/compare/v0.7.3-beta.2...v0.7.3-beta.3)

- [9709169](https://github.com/robinebers/openusage/commit/9709169108004785d34b7d5ecc1cccfd6fd2d8e2) fix(copilot): don't let a placeholder Extra Usage row block the org billing lookup by @robinebers

## v0.7.3-beta.2

### New Features
- feat(providers): credential-detect providers added by updates; unify installs on enabled-list mode ([#838](https://github.com/robinebers/openusage/pull/838)) by @robinebers
- feat(copilot): show org-level AI credit usage for org-managed Business/Enterprise seats ([#843](https://github.com/robinebers/openusage/pull/843)) by @robinebers
- feat(updates): in-popover update banner + Sparkle 2.9.4 focus fix ([#842](https://github.com/robinebers/openusage/pull/842)) by @robinebers
- feat(ui): replace footer split button with a single Options menu ([#841](https://github.com/robinebers/openusage/pull/841)) by @robinebers

### Bug Fixes
- fix(copilot): keep probing other orgs when one org's billing has an outage ([#843](https://github.com/robinebers/openusage/pull/843)) by @robinebers
- fix(notifications): open popover when a pace alert is tapped ([#840](https://github.com/robinebers/openusage/pull/840)) by @robinebers

### Refactor
- refactor(copilot): default both org billing metrics below the expand caret ([#843](https://github.com/robinebers/openusage/pull/843)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.3-beta.1...v0.7.3-beta.2](https://github.com/robinebers/openusage/compare/v0.7.3-beta.1...v0.7.3-beta.2)

- [b15a47e](https://github.com/robinebers/openusage/commit/b15a47ed6df02a5ce6eb0672ed5ffc5aac65e702) fix(copilot): keep probing other orgs when one org's billing has an outage by @robinebers
- [1171895](https://github.com/robinebers/openusage/commit/1171895a30ea2a5764ad6a9c65dbd8cd305b17b2) refactor(copilot): default both org billing metrics below the expand caret by @robinebers
- [8b567ae](https://github.com/robinebers/openusage/commit/8b567aeeb8f53d094dba8af79711e3eaff7679dc) feat(copilot): show org-level AI credit usage for org-managed Business/Enterprise seats by @robinebers
- [7cf5645](https://github.com/robinebers/openusage/commit/7cf564507738c4e4af06d6243e11a5c733dffc0c) feat(updates): in-popover update banner + Sparkle 2.9.4 focus fix by @robinebers
- [db821dd](https://github.com/robinebers/openusage/commit/db821dd2191e94a9a9443adf8af5bc41b21d0948) feat(ui): replace footer split button with a single Options menu by @robinebers
- [224c987](https://github.com/robinebers/openusage/commit/224c987c442a3d87ff14b4366835f7c683727dd4) Open the popover when a pace notification is tapped. by @robinebers
- [1b077d1](https://github.com/robinebers/openusage/commit/1b077d18b30f2cbbda2787735bb23020218e891e) feat(providers): credential-detect providers added by updates; unify installs on enabled-list mode by @robinebers

## v0.7.3-beta.1

### New Features
- feat(onboarding): fresh installs start with detected providers + welcome card ([#830](https://github.com/robinebers/openusage/pull/830)) by @robinebers
- feat(spend): native log scanners + dynamic model pricing, drop ccusage ([#827](https://github.com/robinebers/openusage/pull/827)) by @robinebers

### Bug Fixes
- fix(pricing): override Opus 4.7/4.8 fast-mode rates with Cursor's published pricing ([#835](https://github.com/robinebers/openusage/pull/835)) by @robinebers
- fix(claude): explain CLI login when only the desktop app is signed in ([#828](https://github.com/robinebers/openusage/pull/828)) by @robinebers
- fix(claude): only show desktop-app hint when no CLI credentials are stored ([#828](https://github.com/robinebers/openusage/pull/828)) by @robinebers
- fix(tests): port #828's desktop-app test off the removed CcusageRunner ([#834](https://github.com/robinebers/openusage/pull/834)) by @robinebers
- fix(tests): repair desktop-app-hint test broken by ccusage removal on main ([#830](https://github.com/robinebers/openusage/pull/830)) by @robinebers

### Chores
- docs: add pricing-update skill for syncing the pricing supplement ([#831](https://github.com/robinebers/openusage/pull/831)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.2...v0.7.3-beta.1](https://github.com/robinebers/openusage/compare/v0.7.2...v0.7.3-beta.1)

- [3c5882a](https://github.com/robinebers/openusage/commit/3c5882abb9a23cc85e7776395f0fd0130061c7ec) fix(pricing): override Opus 4.7/4.8 fast-mode rates with Cursor's published pricing by @robinebers
- [4fe8d17](https://github.com/robinebers/openusage/commit/4fe8d17a43a0dd8880a2311f6e8b4b5e73a1543c) fix(tests): port #828's desktop-app test off the removed CcusageRunner by @robinebers
- [e26b1c8](https://github.com/robinebers/openusage/commit/e26b1c83554933d86d585c9a4d2676a5a4cfcfa1) fix(tests): repair desktop-app-hint test broken by ccusage removal on main by @robinebers
- [59008dd](https://github.com/robinebers/openusage/commit/59008dddc2758f76df1d1a8c5ed4f4f170b49bcb) feat(onboarding): fresh installs start with detected providers + welcome card by @robinebers
- [7aeead1](https://github.com/robinebers/openusage/commit/7aeead1ca9e0615289b3e43bef3c5a594aa539b3) docs: add pricing-update skill for syncing the pricing supplement by @robinebers
- [5ea794a](https://github.com/robinebers/openusage/commit/5ea794a75d7a975c9f2cb7a3ef54dde0607ee13f) fix(claude): only show desktop-app hint when no CLI credentials are stored by @robinebers
- [be66c05](https://github.com/robinebers/openusage/commit/be66c0510eb3b4e7f66c5ab06a1ba0863988a7a7) fix(claude): explain CLI login when only the desktop app is signed in by @robinebers
- [68cc5c6](https://github.com/robinebers/openusage/commit/68cc5c6f712bda45490a16469119fcaab5256896) feat(spend): native log scanners + dynamic model pricing, drop ccusage by @robinebers

## v0.7.2

### New Features
- feat(popover): make Customize the primary footer button and cross-link the two screens by @robinebers
- feat(customize): add Reset All Customization button with confirmation ([#815](https://github.com/robinebers/openusage/pull/815)) by @robinebers
- feat(appearance): Increase Transparency toggle + secret-code Party/Drunk easter egg ([#784](https://github.com/robinebers/openusage/pull/784)) by @validatedev

### Bug Fixes
- fix(dashboard): open provider Customize from context menu on metrics by @robinebers
- fix(antigravity): rename pool rows to Session/Weekly for cross-provider consistency by @validatedev
- fix(codex): tolerate fetch latency in fresh-window detection so untouched sessions stop reading 99% left by @robinebers
- fix(antigravity): merged Gemini pool + weekly limits via RetrieveUserQuotaSummary by @validatedev
- fix(notifications): ignore reset timestamp jitter ([#816](https://github.com/robinebers/openusage/pull/816)) by @robinebers

### Chores
- chore(worktree-setup): exclude stale agent worktrees from rsync by @robinebers
- docs(release-swift): stable changelogs span last-stable to this-stable by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1...v0.7.2](https://github.com/robinebers/openusage/compare/v0.7.1...v0.7.2)

- [ed7ef3c](https://github.com/robinebers/openusage/commit/ed7ef3c9393b1ffb14c7aad87cf7423773c1e8d7) chore(worktree-setup): exclude stale agent worktrees from rsync by @robinebers
- [a16ee82](https://github.com/robinebers/openusage/commit/a16ee828e2f1f12df9ff1a572d1cb6d586d9e331) fix(dashboard): open provider Customize from context menu on metrics by @robinebers
- [7ab9208](https://github.com/robinebers/openusage/commit/7ab92087fde58915ea2d2fc5b540cfce5f369d95) fix(antigravity): rename pool rows to Session/Weekly for cross-provider consistency by @validatedev
- [a090ba6](https://github.com/robinebers/openusage/commit/a090ba60b08c29a3b66d2cbeec31b4a503b421bb) fix(codex): tolerate fetch latency in fresh-window detection so untouched sessions stop reading 99% left by @robinebers
- [1ce97bc](https://github.com/robinebers/openusage/commit/1ce97bcc7955e72d95a981c5dde971546264a8ae) fix(antigravity): merged Gemini pool + weekly limits via RetrieveUserQuotaSummary by @validatedev
- [d7411a8](https://github.com/robinebers/openusage/commit/d7411a8d8c78fa72a2d5309878c41bf58b5e2e8a) feat(popover): make Customize the primary footer button and cross-link the two screens by @robinebers
- [d152b09](https://github.com/robinebers/openusage/commit/d152b090d5707adfcb920de2ca2b597355df0b34) fix(notifications): ignore reset timestamp jitter (#816) by @robinebers
- [21a109a](https://github.com/robinebers/openusage/commit/21a109ab4e963a1529caeccacf175bc092308dab) feat(customize): add Reset All Customization button with confirmation (#815) by @robinebers
- [6e513ec](https://github.com/robinebers/openusage/commit/6e513eccf47bea8527420f8cdfc7fcc50702029f) feat(appearance): Increase Transparency toggle + secret-code Party/Drunk easter egg (#784) by @validatedev
- [6aca8aa](https://github.com/robinebers/openusage/commit/6aca8aa1030bf9e4d11292bfd5c5b0205754ee2e) docs(release-swift): stable changelogs span last-stable to this-stable by @robinebers

## v0.7.1

### New Features
- feat(claude): track Fable model-scoped weekly limit from the limits array ([#814](https://github.com/robinebers/openusage/pull/814)) by @robinebers
- feat(copilot): track AI Credits + Extra Usage; fix paid quota rendering ([#807](https://github.com/robinebers/openusage/pull/807)) by @robinebers
- feat(codex): bring back GPT-5.3-Codex-Spark rate-limit meters ([#796](https://github.com/robinebers/openusage/pull/806)) by @robinebers
- feat(zai): add Z.ai provider for GLM Coding Plan usage tracking ([#783](https://github.com/robinebers/openusage/pull/793)) by @robinebers
- feat(openrouter): add OpenRouter usage provider ([#763](https://github.com/robinebers/openusage/pull/763)) by @robinebers
- feat(copilot): add GitHub Copilot usage provider ([#764](https://github.com/robinebers/openusage/pull/764)) by @robinebers
- feat(notifications): quota pace alerts — 3 triggers, launch-prime, per-app stacking ([#633](https://github.com/robinebers/openusage/pull/786)) by @robinebers
- feat(cursor): re-enable spend tracking + warn on unknown-model spend ([#789](https://github.com/robinebers/openusage/pull/789)) by @robinebers
- feat(cursor): price GLM 5.2 in the spend manifest ([#781](https://github.com/robinebers/openusage/pull/781)) by @robinebers
- feat(share): per-provider Copy as Image card ([#762](https://github.com/robinebers/openusage/pull/778)) by @robinebers
- feat(share): Share Screenshot footer submenu + copied-to-clipboard pill ([#785](https://github.com/robinebers/openusage/pull/785)) by @robinebers
- feat(providers): bring back provider quick-link buttons ([#596](https://github.com/robinebers/openusage/pull/779)) by @robinebers
- feat(providers): add quick-link buttons for Devin and Copilot ([#799](https://github.com/robinebers/openusage/pull/799)) by @robinebers
- feat(openrouter): add Activity and Credits quick-link buttons ([#795](https://github.com/robinebers/openusage/pull/795)) by @robinebers
- feat(customize): undo widget removal ([#603](https://github.com/robinebers/openusage/pull/771)) by @robinebers
- Customize: provider list → detail, on/off + API keys in Customize, stars ([#797](https://github.com/robinebers/openusage/pull/797)) by @robinebers

### Bug Fixes
- fix(cursor): price Claude Sonnet 5 in spend imputation manifest ([#813](https://github.com/robinebers/openusage/pull/813)) by @robinebers
- fix: dynamic widget height for single-provider users ([#800](https://github.com/robinebers/openusage/pull/810)) by @robinebers
- fix(claude): surface re-login warning when login lacks user:profile scope ([#782](https://github.com/robinebers/openusage/pull/794)) by @robinebers
- fix(spend): no-usage period reads "No data" for every provider ([#790](https://github.com/robinebers/openusage/pull/790)) by @robinebers
- fix(providers): resolve env-var API keys from the login shell in packaged builds ([#788](https://github.com/robinebers/openusage/pull/788)) by @robinebers
- fix(codex): refresh OAuth token by JWT exp, not a hardcoded 8-day age ([#516](https://github.com/robinebers/openusage/pull/769)) by @robinebers
- fix(antigravity): show "Not started" for unused 5-hour quota pools ([#761](https://github.com/robinebers/openusage/pull/761)) by @robinebers
- fix(tests): allow OpenRouter Activity/Credits quick-link labels ([#805](https://github.com/robinebers/openusage/pull/805)) by @robinebers

### Chores
- chore(notifications): debug-log each pace-notification decision ([#811](https://github.com/robinebers/openusage/pull/811)) by @robinebers
- chore: strict issue-first PR policy + faster stale + AGENTS-aligned PR template ([#804](https://github.com/robinebers/openusage/pull/804)) by @robinebers
- chore(codex): drop parsing of retired per-model and review rate limits by @robinebers
- chore(deps): bump github.com/sindresorhus/keyboardshortcuts ([#766](https://github.com/robinebers/openusage/pull/766)) by @dependabot[bot]
- chore(deps): bump actions/checkout from 6 to 7 ([#765](https://github.com/robinebers/openusage/pull/765)) by @dependabot[bot]
- docs: restore README hero screenshot and trailing newline by @robinebers
- docs: add Installation section with Homebrew cask and latest release DMG by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0...v0.7.1](https://github.com/robinebers/openusage/compare/v0.7.0...v0.7.1)

## v0.7.1-beta.7

### Bug Fixes
- cursor: price Claude Sonnet 5 in spend imputation manifest ([#813](https://github.com/robinebers/openusage/pull/813)) by @robinebers
- Dynamic widget height for single-provider users ([#810](https://github.com/robinebers/openusage/pull/810)) by @robinebers

### Chores
- notifications: debug-log each pace-notification decision ([#811](https://github.com/robinebers/openusage/pull/811)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1-beta.6...v0.7.1-beta.7](https://github.com/robinebers/openusage/compare/v0.7.1-beta.6...v0.7.1-beta.7)

- [e56c360](https://github.com/robinebers/openusage/commit/e56c360b230924658da36f8ac16fdce06add29ab) chore(notifications): debug-log each pace-notification decision (#811) by @robinebers
- [f0aacfc](https://github.com/robinebers/openusage/commit/f0aacfca006ced72ef5ca086d27dbe5a75bea381) fix(cursor): price Claude Sonnet 5 in spend imputation manifest (#813) by @robinebers
- [0ebd9e4](https://github.com/robinebers/openusage/commit/0ebd9e44a81d3063da583158fe31abf1cbb5b38a) fix: dynamic widget height for single-provider users (#800) (#810) by @robinebers

## v0.7.1-beta.6

### New Features
- copilot: track AI Credits + Extra Usage; fix paid quota rendering ([#807](https://github.com/robinebers/openusage/pull/807)) by @robinebers
- codex: bring back GPT-5.3-Codex-Spark rate-limit meters ([#806](https://github.com/robinebers/openusage/pull/806)) by @robinebers
- openrouter: add Activity and Credits quick-link buttons ([#795](https://github.com/robinebers/openusage/pull/795)) by @robinebers
- providers: add quick-link buttons for Devin and Copilot ([#799](https://github.com/robinebers/openusage/pull/799)) by @robinebers
- Customize: provider list → detail, on/off + API keys in Customize, stars ([#797](https://github.com/robinebers/openusage/pull/797)) by @robinebers

### Bug Fixes
- tests: allow OpenRouter Activity/Credits quick-link labels ([#805](https://github.com/robinebers/openusage/pull/805)) by @robinebers

### Chores
- strict issue-first PR policy + faster stale + AGENTS-aligned PR template ([#804](https://github.com/robinebers/openusage/pull/804)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1-beta.5...v0.7.1-beta.6](https://github.com/robinebers/openusage/compare/v0.7.1-beta.5...v0.7.1-beta.6)

- [c6e4cb9](https://github.com/robinebers/openusage/commit/c6e4cb95137d9d0be3d953d6f512628153054265) feat(copilot): track AI Credits + Extra Usage; fix paid quota rendering (#807) by @robinebers
- [149dcd9](https://github.com/robinebers/openusage/commit/149dcd94ef00968826a2427a79be23a335e40b23) feat(codex): bring back GPT-5.3-Codex-Spark rate-limit meters (#796) (#806) by @robinebers
- [5452c3f](https://github.com/robinebers/openusage/commit/5452c3f4ae7efdd852683b62889c33f2f114a47b) fix(tests): allow OpenRouter Activity/Credits quick-link labels (#805) by @robinebers
- [7a5daaa](https://github.com/robinebers/openusage/commit/7a5daaa3dc307244a48bcb539941996c93e1557e) chore: strict issue-first PR policy + faster stale + AGENTS-aligned PR template (#804) by @robinebers
- [807ee3f](https://github.com/robinebers/openusage/commit/807ee3f1bfd15f9528c59d4bc10102645d3809b3) feat(openrouter): add Activity and Credits quick-link buttons (#795) by @robinebers
- [402824d](https://github.com/robinebers/openusage/commit/402824d9cafb7fa47585c2c3621a212d9d7e8c9c) feat(providers): add quick-link buttons for Devin and Copilot (#799) by @robinebers
- [2fccb51](https://github.com/robinebers/openusage/commit/2fccb5127fff7b86d13b728f9f0b45ffd167e3d6) Customize: provider list → detail, on/off + API keys in Customize, stars (#797) by @robinebers

## v0.7.1-beta.5

### New Features
- Add Z.ai provider for GLM Coding Plan usage tracking ([#793](https://github.com/robinebers/openusage/pull/793)) by @robinebers

### Bug Fixes
- Surface re-login warning when Claude login lacks the user:profile scope ([#794](https://github.com/robinebers/openusage/pull/794)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1-beta.4...v0.7.1-beta.5](https://github.com/robinebers/openusage/compare/v0.7.1-beta.4...v0.7.1-beta.5)

- [9790407](https://github.com/robinebers/openusage/commit/9790407efcdd0c2a1775d7779d46eecd1d675be4) feat(zai): add Z.ai provider for GLM Coding Plan usage tracking (#783) (#793) by @robinebers
- [e040e86](https://github.com/robinebers/openusage/commit/e040e86241f453323027e131c7fbeed257b9644b) fix(claude): surface re-login warning when login lacks user:profile scope (#782) (#794) by @robinebers

## v0.7.1-beta.4

### New Features
- Re-enable Cursor spend tracking and warn on unknown-model spend ([#789](https://github.com/robinebers/openusage/pull/789)) by @robinebers

### Bug Fixes
- No-usage period reads "No data" for every provider ([#790](https://github.com/robinebers/openusage/pull/790)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1-beta.3...v0.7.1-beta.4](https://github.com/robinebers/openusage/compare/v0.7.1-beta.3...v0.7.1-beta.4)

- [9f5eb51](https://github.com/robinebers/openusage/commit/9f5eb51bcdaa01a7612ad0cd0ef557325fdfcb99) feat(cursor): re-enable spend tracking + warn on unknown-model spend (#789) by @robinebers
- [028c25c](https://github.com/robinebers/openusage/commit/028c25cf686b17c439e19192b3e5a1a466c7f887) fix(spend): no-usage period reads "No data" for every provider (#790) by @robinebers

## v0.7.1-beta.3

### Bug Fixes
- Resolve env-var API keys (e.g. `OPENROUTER_API_KEY`) from the login shell in packaged builds, and remove the "Stored in …" caption from the API Keys editor ([#788](https://github.com/robinebers/openusage/pull/788)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1-beta.2...v0.7.1-beta.3](https://github.com/robinebers/openusage/compare/v0.7.1-beta.2...v0.7.1-beta.3)

- [8d0b6c7](https://github.com/robinebers/openusage/commit/8d0b6c74415a644ef4f39258433df1da261fae25) fix(providers): resolve env-var API keys from the login shell in packaged builds (#788) by @robinebers

## v0.7.1-beta.2

### New Features
- Add OpenRouter usage provider ([#763](https://github.com/robinebers/openusage/pull/763)) by @robinebers
- Quota pace alerts — 3 triggers, launch-prime, per-app stacking ([#786](https://github.com/robinebers/openusage/pull/786)) by @robinebers
- Share Screenshot footer submenu + copied-to-clipboard pill ([#785](https://github.com/robinebers/openusage/pull/785)) by @robinebers

### Bug Fixes
- Refresh Codex OAuth token by JWT exp, not a hardcoded 8-day age ([#769](https://github.com/robinebers/openusage/pull/769)) by @robinebers

### Chores
- Drop parsing of retired Codex per-model and review rate limits by @robinebers
- Restore README hero screenshot and trailing newline by @robinebers
- Add Installation section with Homebrew cask and latest release DMG by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.1-beta.1...v0.7.1-beta.2](https://github.com/robinebers/openusage/compare/v0.7.1-beta.1...v0.7.1-beta.2)

- [386fcfe](https://github.com/robinebers/openusage/commit/386fcfeb3186ec9f3fe3bd43a8c7d7a4db8efd21) chore(codex): drop parsing of retired per-model and review rate limits by @robinebers
- [8360e93](https://github.com/robinebers/openusage/commit/8360e93717c3af04ff27cf49cd1d7274693dac4f) feat(openrouter): add OpenRouter usage provider (#763) by @robinebers
- [1cf2eb4](https://github.com/robinebers/openusage/commit/1cf2eb4f418299707aac50b60df324c1556a2374) feat(notifications): quota pace alerts — 3 triggers, launch-prime, per-app stacking (#633) (#786) by @robinebers
- [fd0890e](https://github.com/robinebers/openusage/commit/fd0890ef65536ffdd4875e7a75a1531850f70ba1) feat(share): Share Screenshot footer submenu + copied-to-clipboard pill (#785) by @robinebers
- [b50efbb](https://github.com/robinebers/openusage/commit/b50efbb41f71520112be32f823c896de34813823) docs: restore README hero screenshot and trailing newline by @robinebers
- [2eada69](https://github.com/robinebers/openusage/commit/2eada69bc904e9268264713bc87761afe94f8f7a) docs: add Installation section with Homebrew cask and latest release DMG by @robinebers
- [42ce1e2](https://github.com/robinebers/openusage/commit/42ce1e2cde443d443dde59c9ccd941adf26af44b) fix(codex): refresh OAuth token by JWT exp, not a hardcoded 8-day age (#516) (#769) by @robinebers

## v0.7.1-beta.1

### New Features
- Add GitHub Copilot usage provider ([#764](https://github.com/robinebers/openusage/pull/764)) by @robinebers
- Undo widget removal ([#603](https://github.com/robinebers/openusage/pull/771)) by @robinebers
- Price GLM 5.2 in the spend manifest ([#781](https://github.com/robinebers/openusage/pull/781)) by @robinebers
- Bring back provider quick-link buttons ([#596](https://github.com/robinebers/openusage/pull/779)) by @robinebers
- Per-provider Copy as Image card ([#762](https://github.com/robinebers/openusage/pull/778)) by @robinebers

### Bug Fixes
- Show "Not started" for unused 5-hour quota pools (Antigravity) ([#761](https://github.com/robinebers/openusage/pull/761)) by @robinebers

### Chores
- Bump github.com/sindresorhus/keyboardshortcuts ([#766](https://github.com/robinebers/openusage/pull/766)) by @dependabot
- Bump actions/checkout from 6 to 7 ([#765](https://github.com/robinebers/openusage/pull/765)) by @dependabot

---

### Changelog
**Full Changelog**: [v0.7.0...v0.7.1-beta.1](https://github.com/robinebers/openusage/compare/v0.7.0...v0.7.1-beta.1)

- [c74998a](https://github.com/robinebers/openusage/commit/c74998a6bc1f0e53855c936a36e3a2ef71a4df98) feat(copilot): add GitHub Copilot usage provider (#764) by @robinebers
- [7530469](https://github.com/robinebers/openusage/commit/75304694e84ed86b5e3cdc425e4c3fb24bc3b26c) fix(antigravity): show "Not started" for unused 5-hour quota pools (#761) by @robinebers
- [6c3d034](https://github.com/robinebers/openusage/commit/6c3d034a990bdb618d8a3ea7cab3d0c8002ac9d9) feat(customize): undo widget removal (#603) (#771) by @robinebers
- [f159788](https://github.com/robinebers/openusage/commit/f159788361fc29f6ee84ac722d8e087a327a4de9) feat(cursor): price GLM 5.2 in the spend manifest (#781) by @robinebers
- [bf7fa4d](https://github.com/robinebers/openusage/commit/bf7fa4d6e89fc6a34e11f02f65b645257d985a02) feat(providers): bring back provider quick-link buttons (#596) (#779) by @robinebers
- [78ef4a7](https://github.com/robinebers/openusage/commit/78ef4a70c368f847302ebf71da296445146271eb) feat(share): per-provider Copy as Image card (#762) (#778) by @robinebers
- [c148a4c](https://github.com/robinebers/openusage/commit/c148a4c35c929fb8fd3d0363181f625f71d3418a) chore(deps): bump github.com/sindresorhus/keyboardshortcuts (#766) by @dependabot
- [e62400d](https://github.com/robinebers/openusage/commit/e62400de6ce09eeb911013721ac15705815e3771) chore(deps): bump actions/checkout from 6 to 7 (#765) by @dependabot

## v0.7.0

**A brand-new OpenUsage.** The app has been rebuilt from the ground up to be faster, lighter, and feel right at home on your Mac.

> **Coming from an earlier version?** This is a fresh start. Your usage and sign-ins are still read straight from your machine — but the app and its look are all new.

### Highlights

- **Rebuilt for Mac** — quicker to open, lighter to run, and a clean, modern look. Runs on macOS Sequoia and later, on both Apple Silicon and Intel Macs.
- **More providers** — Claude, Codex, Cursor, Grok, Devin, and Antigravity, all in one place.
- **Usage trends** — a quick sparkline of recent usage for Claude, Codex, Cursor, and Grok.
- **Pacing** — see whether you're ahead or behind, with a "Limit in 3h 45m" estimate and an optional always-on view.
- **Clearer spend** — cost and tokens shown side by side, with a clean "$0.00 · 0 tokens" when there's nothing to show yet.
- **Codex limit resets** — see when your limits refresh, right in the menu bar and popover.
- **Make it yours** — resize the panel, expand extra metrics, reorder providers, pin your favorites to the menu bar, and right-click for quick actions.
- **Private by default** — optional, anonymous usage and crash reporting you can turn off anytime.

### New in this release

- **Your settings now stick** — updating no longer resets your layout, pins, and preferences.
- **More reliable Claude sign-in** — steadier connection and clearer messages when something needs attention.
- **Cursor** — spend is temporarily hidden while Cursor's own usage data is delayed, so you don't see misleading numbers.
- Smaller fixes and polish throughout.

---

### Changelog

**Full Changelog**: [v0.6.28...v0.7.0](https://github.com/robinebers/openusage/compare/v0.6.28...v0.7.0)

Thanks to @robinebers, @davidarny, and @validatedev.

## v0.7.0-beta.16

### New Features
- Anonymous opt-out PostHog usage analytics ([#735](https://github.com/robinebers/openusage/pull/735)) by @robinebers
- Anonymous crash + uncaught-exception reporting ([#739](https://github.com/robinebers/openusage/pull/739)) by @robinebers
- Add Antigravity provider ([#745](https://github.com/robinebers/openusage/pull/745)) by @robinebers

### Bug Fixes
- Remove discontinued Sonnet weekly limit ([#744](https://github.com/robinebers/openusage/pull/744)) by @robinebers
- ccusage: local-time day buckets, no fabricated $0.00 for unreported days ([#746](https://github.com/robinebers/openusage/pull/746)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.15...v0.7.0-beta.16](https://github.com/robinebers/openusage/compare/v0.7.0-beta.15...v0.7.0-beta.16)

- [9d732c7](https://github.com/robinebers/openusage/commit/9d732c754e30e2105885214d4aae60c0c51a969d) fix(ccusage): local-time day buckets, no fabricated $0.00 for unreported days (#746) by @robinebers
- [e5cf2f7](https://github.com/robinebers/openusage/commit/e5cf2f7cc85c2cd278d6ec96d942d626eff33ba7) fix(claude): remove discontinued Sonnet weekly limit (#744) by @robinebers
- [dc2a80d](https://github.com/robinebers/openusage/commit/dc2a80dcd4bc22a12d2319d69d4b99e0cf4a2967) feat(antigravity): add Antigravity provider (#745) by @robinebers
- [67e546b](https://github.com/robinebers/openusage/commit/67e546b77063ac40328bed68e6394923038b2a66) feat(telemetry): anonymous crash + uncaught-exception reporting (#739) by @robinebers
- [c344732](https://github.com/robinebers/openusage/commit/c34473212c85812a8dd65c596badeeb22eb09fe7) feat(telemetry): anonymous opt-out PostHog usage analytics (#735) by @robinebers
- [1765ba7](https://github.com/robinebers/openusage/commit/1765ba7499cdb15b2ad1ecfa95e440f3475ea447) docs: simplify release-swift skill and document release channels by @robinebers
- [57d210a](https://github.com/robinebers/openusage/commit/57d210a9b0e4d9ec242a9745b110aa36d544c34a) chore: preserve Tauri updater manifest during Swift flip by @robinebers
- [4d1158b](https://github.com/robinebers/openusage/commit/4d1158b3431505864cb9178abe9b8e52e1872dda) chore: prepare Swift branch cutover by @robinebers
- [a6d6050](https://github.com/robinebers/openusage/commit/a6d605069a729e1f1b8f2848f89757d332a4f8ab) chore: add macOS agent skills and skills-lock by @robinebers

---

## v0.7.0-beta.15

### New Features
- feat(popover): coordinated-morph auto-resize for the menu-bar panel ([#730](https://github.com/robinebers/openusage/pull/730)) by @robinebers
- feat(popover): System Settings grouped surface + Settings-primary footer ([#726](https://github.com/robinebers/openusage/pull/726)) by @robinebers

### Bug Fixes
- Centered Customize/Settings header + per-provider reset menu ([#734](https://github.com/robinebers/openusage/pull/734)) by @robinebers
- fix(settings): rename Startup→General, Menu Style→Icon Style ([#733](https://github.com/robinebers/openusage/pull/733)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.14...v0.7.0-beta.15](https://github.com/robinebers/openusage/compare/v0.7.0-beta.14...v0.7.0-beta.15)

- [bb8876a](https://github.com/robinebers/openusage/commit/bb8876aeae698bd696ee67bdc31d0a6ce967f96e) Centered Customize/Settings header + per-provider reset menu (#729) (#734) by @robinebers
- [b41f139](https://github.com/robinebers/openusage/commit/b41f1396a1976856831b6d59fb13e0ac311442ec) fix(settings): rename Startup→General, Menu Style→Icon Style (#733) by @robinebers
- [0ad7edc](https://github.com/robinebers/openusage/commit/0ad7edcdea4f81d9ef47c5357ccda70b30922a41) feat(popover): coordinated-morph auto-resize for the menu-bar panel (#730) by @robinebers
- [098777b](https://github.com/robinebers/openusage/commit/098777be0fc83bb14ebe1265a266542b5995b31d) feat(popover): System Settings grouped surface + Settings-primary footer (#726) by @robinebers

---

## v0.7.0-beta.14

### New Features
- feat(popover): opaque body + content-aware Liquid Glass footer/header ([#724](https://github.com/robinebers/openusage/pull/724)) by @robinebers

### Bug Fixes
- fix(build): stamp linked SDK 26 so AppKit renders modern Liquid Glass controls ([#725](https://github.com/robinebers/openusage/pull/725)) by @robinebers
- Fix Cursor credits and extra usage balances ([#723](https://github.com/robinebers/openusage/pull/723)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.13...v0.7.0-beta.14](https://github.com/robinebers/openusage/compare/v0.7.0-beta.13...v0.7.0-beta.14)

- [f72e514](https://github.com/robinebers/openusage/commit/f72e514235375859f0f6f96052d48f2289c19e99) fix(build): stamp linked SDK 26 so AppKit renders modern Liquid Glass controls (#725) by @robinebers
- [3760233](https://github.com/robinebers/openusage/commit/376023305f7ee76a8ba8fb3dcc8e6f929bd740a8) feat(popover): opaque body + content-aware Liquid Glass footer/header (#724) by @robinebers
- [f8e7ff7](https://github.com/robinebers/openusage/commit/f8e7ff779d2e288ac0454915b2c3473f969a7cb7) Fix Cursor credits and extra usage balances (#723) by @robinebers

## v0.7.0-beta.13

> Heads up: while OpenUsage is in Early Access, updating to a new beta resets all settings — layout, pins, preferences, and the menu-bar shortcut — back to defaults. Betas ship no settings migrations, so each one starts from a clean slate.

### New Features
- Reset all settings to defaults on every beta update (no migrations during Early Access) by @robinebers
- Liquid Glass split button in the footer ([#722](https://github.com/robinebers/openusage/pull/722)) by @robinebers
- Add expandable dashboard metrics by @robinebers
- Show "Not started" for unused Codex/Claude sessions; simplify pace ticks ([#719](https://github.com/robinebers/openusage/pull/719)) by @robinebers
- Make the menu-bar panel user-resizable ([#717](https://github.com/robinebers/openusage/pull/717)) by @robinebers
- Remove the Reduce Transparency setting; the popover keeps its Liquid Glass surface ([#718](https://github.com/robinebers/openusage/pull/718)) by @robinebers

### Bug Fixes
- Render tooltips above the popover and wrap long text ([#715](https://github.com/robinebers/openusage/pull/715)) by @davidarny
- Fail loudly on malformed custom OAuth URL instead of crashing ([#700](https://github.com/robinebers/openusage/pull/700)) by @robinebers
- Try all Claude credential sources with fallback on auth failure ([#694](https://github.com/robinebers/openusage/pull/694)) by @robinebers
- Restrict Usage Trend hover to the mini chart, not the label ([#716](https://github.com/robinebers/openusage/pull/716)) by @robinebers
- Fix pace marker placement: true even-pace line in both views ([#714](https://github.com/robinebers/openusage/pull/714)) by @robinebers
- Refine row/provider right-click menus + footer pull-down button ([#713](https://github.com/robinebers/openusage/pull/713)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.12...v0.7.0-beta.13](https://github.com/robinebers/openusage/compare/v0.7.0-beta.12...v0.7.0-beta.13)

- [2d47fb4](https://github.com/robinebers/openusage/commit/2d47fb4164ee9b0559d4f5f6f631cd8bbe257f18) feat(settings): reset all settings on beta version changes by @robinebers
- [a234aeb](https://github.com/robinebers/openusage/commit/a234aeb8bac97df99f3f9c025e280a45a6ff3f61) fix(popover): restore translucent footer with behind-window glass by @robinebers
- [730ffa7](https://github.com/robinebers/openusage/commit/730ffa7d0435675edd63695fc4ebc026b3f7824b) feat(popover): Liquid Glass split button in the footer (#722) by @robinebers
- [d93a745](https://github.com/robinebers/openusage/commit/d93a7451ebd05164eb79c8229aaec6d3ddfd9a44) Add expandable dashboard metrics by @robinebers
- [1c13b7d](https://github.com/robinebers/openusage/commit/1c13b7de01ff9b5394a29fe1804be6a42b39bd08) feat(pacing): show "Not started" for unused Codex/Claude sessions; simplify pace ticks (#719) by @robinebers
- [6faaf25](https://github.com/robinebers/openusage/commit/6faaf252379751423f68b378fa9379ad9b0eb64c) feat(popover): solid opaque surface; drop Reduce Transparency toggle (#718) by @robinebers
- [4aca0ba](https://github.com/robinebers/openusage/commit/4aca0ba83b83a39c7c17f1f52a3bd10e5dce040a) fix(tooltip): render above popover and wrap long text (#715) by @davidarny
- [11d673a](https://github.com/robinebers/openusage/commit/11d673a6f859840d1f96e83f67ca76443eb5f567) fix(claude): fail loudly on malformed custom OAuth URL instead of crashing (#700) by @robinebers
- [39ad9f3](https://github.com/robinebers/openusage/commit/39ad9f32a1d39846c3c735874921ccedd1d98855) fix(claude): try all credential sources with fallback on auth failure (#687) (#694) by @robinebers
- [cf8ee7b](https://github.com/robinebers/openusage/commit/cf8ee7b2f6ef39ebaec06c7898b64ffdca7b3415) Restrict usage trend hover to the mini chart, not the label (#716) by @robinebers
- [336821d](https://github.com/robinebers/openusage/commit/336821d0e26841c3d9b69f704671f65b9782767b) feat(popover): make the menu-bar panel user-resizable (#717) by @robinebers
- [dea1d2d](https://github.com/robinebers/openusage/commit/dea1d2d76ffbd093e1380d9b1f39623abcac334b) Fix pace marker placement: true even-pace line in both views (#714) by @robinebers
- [7937806](https://github.com/robinebers/openusage/commit/79378065afab901700a202799462330621efdf48) Refine row/provider right-click menus + footer pull-down button (#713) by @robinebers

## v0.7.0-beta.12

### New Features
- Add "Always Show Pacing" setting for on-track meters ([#707](https://github.com/robinebers/openusage/pull/707)) by @robinebers
- Extend Usage Trend sparkline to Cursor and Grok ([#698](https://github.com/robinebers/openusage/pull/698)) by @robinebers
- Default Reduce Transparency on for readability ([#691](https://github.com/robinebers/openusage/pull/691)) by @robinebers
- Add provider-header drag handle ([#677](https://github.com/robinebers/openusage/pull/677)) by @robinebers
- Add Usage Trend sparkline for Claude and Codex ([#669](https://github.com/robinebers/openusage/pull/669)) by @davidarny

### Bug Fixes
- Fix metric value tooltips ([#710](https://github.com/robinebers/openusage/pull/710)) by @robinebers
- Reorder default metric customization ([#711](https://github.com/robinebers/openusage/pull/711)) by @robinebers
- Fix Codex session usage percent ([#708](https://github.com/robinebers/openusage/pull/708)) by @robinebers
- Fix menu bar metric units ([#709](https://github.com/robinebers/openusage/pull/709)) by @robinebers
- Clamp quota percent meters to 0–100 ([#706](https://github.com/robinebers/openusage/pull/706)) by @robinebers
- Scope snapshot freshness to the running session ([#702](https://github.com/robinebers/openusage/pull/702)) by @robinebers
- Top-leading back nav on Customize/Settings; unify Customize header ([#699](https://github.com/robinebers/openusage/pull/699)) by @robinebers
- Unify Extra Usage number formatting via MetricFormatter ([#695](https://github.com/robinebers/openusage/pull/695)) by @robinebers
- Restore estimate note on spend-row ⓘ tooltip ([#692](https://github.com/robinebers/openusage/pull/692)) by @robinebers

### Refactor
- Streamline Swift codebase for release (incl. #690) ([#693](https://github.com/robinebers/openusage/pull/693)) by @robinebers

### Chores
- Document AGENTS.md as agent instruction source by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.11...v0.7.0-beta.12](https://github.com/robinebers/openusage/compare/v0.7.0-beta.11...v0.7.0-beta.12)

- [ab503ec](https://github.com/robinebers/openusage/commit/ab503ec7d6fbeb2bdc7ec7b48056b8708da7a292) fix metric value tooltips (#710) by @robinebers
- [0738d38](https://github.com/robinebers/openusage/commit/0738d386c183b0b789502fffee319d35a55d64ba) Reorder default metric customization (#711) by @robinebers
- [a4cba27](https://github.com/robinebers/openusage/commit/a4cba27a11acd9cec7148eaa6ecb4d1b6705b964) Fix Codex session usage percent (#708) by @robinebers
- [9afa03f](https://github.com/robinebers/openusage/commit/9afa03f6be6b64112b6664aaa42dfbda2460b393) Document AGENTS.md as agent instruction source by @robinebers
- [e40f37d](https://github.com/robinebers/openusage/commit/e40f37d68b1eb9c1c4c62c376b537bc450faca9c) Fix menu bar metric units (#709) by @robinebers
- [da039fe](https://github.com/robinebers/openusage/commit/da039fe8ba10a7ed6cf71a08d73c1e27bc8647f1) feat(dashboard): add "Always Show Pacing" setting for on-track meters (#685) (#707) by @robinebers
- [3664118](https://github.com/robinebers/openusage/commit/36641184e2808195a9882433404d0eae20fc6b70) fix(metrics): clamp quota percent meters to 0–100 (#703) (#706) by @robinebers
- [5faf25c](https://github.com/robinebers/openusage/commit/5faf25c311ca230e1c20d869606ce8bdc4b17de1) fix(cache): scope snapshot freshness to the running session (#697) (#702) by @robinebers
- [f338734](https://github.com/robinebers/openusage/commit/f3387349e1c722b5b321e9ddc406ada17230600a) Top-leading back nav on Customize/Settings; unify Customize header (#699) by @robinebers
- [b545135](https://github.com/robinebers/openusage/commit/b545135d862faaf7f150d49a605a969bb13730ca) feat(dashboard): extend Usage Trend sparkline to Cursor and Grok (#688) (#698) by @robinebers
- [0da519b](https://github.com/robinebers/openusage/commit/0da519bb4a8e019922de37b4576d4d23183ecede) fix(format): unify Extra Usage number formatting via MetricFormatter (#658) (#695) by @robinebers
- [f9a047d](https://github.com/robinebers/openusage/commit/f9a047d84a082642e044759fcbc51bec533aa6b7) refactor: streamline Swift codebase for release (incl. #690) (#693) by @robinebers
- [bac1132](https://github.com/robinebers/openusage/commit/bac1132afe7ef795c7aad5337ab29a2a1ebd3e03) fix(dashboard): restore estimate note on spend-row ⓘ tooltip (#683) (#692) by @robinebers
- [260542a](https://github.com/robinebers/openusage/commit/260542a5d8f8df86b1411252ef9a3e143ce1a78b) feat(settings): default Reduce Transparency on for readability (#691) by @robinebers
- [8836031](https://github.com/robinebers/openusage/commit/8836031f238b977158c1099bc230a6bd9fae5e3d) feat(dashboard): add provider-header drag handle (#677) by @robinebers
- [be801f1](https://github.com/robinebers/openusage/commit/be801f134bcdf1585e12678855bb15ed477ebe23) feat(dashboard): add Usage Trend sparkline for Claude and Codex (#669) by @davidarny

## v0.7.0-beta.11

### New Features
- feat(codex): show rate-limit reset credits with per-credit expiry ([#675](https://github.com/robinebers/openusage/pull/675)) by @robinebers
- feat(menubar): add right-click context menu with Settings and Quit ([#671](https://github.com/robinebers/openusage/pull/671)) by @davidarny

### Bug Fixes
- fix(popover): clear stray focus ring on open, click-away, and close ([#674](https://github.com/robinebers/openusage/pull/674)) by @davidarny
- fix(dev): fall back to the prebuilt icon when actool fails in build_and_run.sh ([#673](https://github.com/robinebers/openusage/pull/673)) by @davidarny
- fix(dashboard): flag stale snapshots with an "Updated X ago" hint ([#668](https://github.com/robinebers/openusage/pull/668)) by @davidarny
- fix(refresh): stop runaway refresh storm that drops the menu-bar item ([#665](https://github.com/robinebers/openusage/pull/665)) by @robinebers
- hardening: fix local-API crash + MainActor freeze; replace silent fallbacks with loud failures ([#667](https://github.com/robinebers/openusage/pull/667)) by @robinebers

### Chores
- perf(refresh): cache ccusage runner resolution and snapshot blob ([#672](https://github.com/robinebers/openusage/pull/672)) by @davidarny

---

### Changelog
**Full Changelog**: [v0.7.0-beta.10...v0.7.0-beta.11](https://github.com/robinebers/openusage/compare/v0.7.0-beta.10...v0.7.0-beta.11)

- [2082b39](https://github.com/robinebers/openusage/commit/2082b39111dc94af77bdd7eaaadd56b857bc5f88) feat(codex): show rate-limit reset credits with per-credit expiry (#675) by @robinebers
- [bf66276](https://github.com/robinebers/openusage/commit/bf66276b6460491b691ab82f115f05f6dcc9a672) perf(refresh): cache ccusage runner resolution and snapshot blob (#672) by @davidarny
- [64e2d13](https://github.com/robinebers/openusage/commit/64e2d130c96d7e9f3457ca11c211e156f9c7f728) fix(popover): clear stray focus ring on open, click-away, and close (#674) by @davidarny
- [b4d828a](https://github.com/robinebers/openusage/commit/b4d828a21ed40fdba84ed621873a3c9d99769103) fix(dev): fall back to the prebuilt icon when actool fails in build_and_run.sh (#673) by @davidarny
- [03782a7](https://github.com/robinebers/openusage/commit/03782a7b3dc27db062eae041a9d0167921541fd9) feat(menubar): add right-click context menu with Settings and Quit (#671) by @davidarny
- [7769bfc](https://github.com/robinebers/openusage/commit/7769bfc96c27ff993bf6a5778a376391cfea56c2) fix(dashboard): flag stale snapshots with an "Updated X ago" hint (#582) (#668) by @davidarny
- [b05f794](https://github.com/robinebers/openusage/commit/b05f794e7de98fa723d987a4df434ab31a6e3909) fix(refresh): stop runaway refresh storm that drops the menu-bar item (#665) by @robinebers
- [f1afaa8](https://github.com/robinebers/openusage/commit/f1afaa846ce1d3e290c159bd50c2b6ba834dfa04) hardening: fix local-API crash + MainActor freeze; replace silent fallbacks with loud failures (#667) by @robinebers

---

## v0.7.0-beta.10

### New Features
- feat(footer): fold Settings + Check for Updates into the More menu ([#657](https://github.com/robinebers/openusage/pull/657)) by @robinebers
- feat(updates): check for updates hourly instead of daily ([#655](https://github.com/robinebers/openusage/pull/655)) by @robinebers

### Bug Fixes
- fix(tooltip): reveal hover tooltips after a short delay, not the slow native one ([#660](https://github.com/robinebers/openusage/pull/660)) by @validatedev
- fix(spend): show "$0.00 · 0 tokens" for zero-usage periods, add tokens unit ([#656](https://github.com/robinebers/openusage/pull/656)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.9...v0.7.0-beta.10](https://github.com/robinebers/openusage/compare/v0.7.0-beta.9...v0.7.0-beta.10)

- [4f02053](https://github.com/robinebers/openusage/commit/4f02053df0ba6f9a8380a1cb87bf1698dadf2d59) fix(tooltip): reveal hover tooltips after a short delay, not the slow native one (#660) by @validatedev
- [040c511](https://github.com/robinebers/openusage/commit/040c5115ea5fbaab45b14b68838b3ea52d51ce1c) feat(footer): fold Settings + Check for Updates into the More menu (#657) by @robinebers
- [c436284](https://github.com/robinebers/openusage/commit/c436284e91b57432787cdb5683c4a9909eb85991) fix(spend): show "$0.00 · 0 tokens" for zero-usage periods, add tokens unit (#656) by @robinebers
- [2a9cf92](https://github.com/robinebers/openusage/commit/2a9cf929a6c8a79831d948cbefa000a99c87e4d1) feat(updates): check for updates hourly instead of daily (#655) by @robinebers

---

## v0.7.0-beta.9

### New Features
- Grok local spend tiles + unify spend tiles across providers ([#650](https://github.com/robinebers/openusage/pull/650)) by @robinebers

### Bug Fixes
- Host the dashboard in a key-capable NSPanel (reliable Esc/Return) ([#652](https://github.com/robinebers/openusage/pull/652)) by @robinebers
- Unify popover max height across Customize and Settings ([#651](https://github.com/robinebers/openusage/pull/651)) by @robinebers

---

### Changelog
**Full Changelog**: [v0.7.0-beta.8...v0.7.0-beta.9](https://github.com/robinebers/openusage/compare/v0.7.0-beta.8...v0.7.0-beta.9)

- [b6c6fcc](https://github.com/robinebers/openusage/commit/b6c6fccc3740063626f4a25b7cacd90376419ed7) fix(popover): host the dashboard in a key-capable NSPanel (reliable Esc/Return) (#652) by @robinebers
- [849862f](https://github.com/robinebers/openusage/commit/849862f4650a680d2b15bc63b7fd0244a58df9b2) fix: unify popover max height across Customize and Settings (#591) (#651) by @robinebers
- [210a395](https://github.com/robinebers/openusage/commit/210a39552b1af7e091288efd21a04a707cf2137c) feat: Grok local spend tiles + unify spend tiles across providers (#646) (#650) by @robinebers

## v0.7.0-beta.8

### New Features
- Split spend into cost/tokens, carry raw metric values (#641, #647) by @robinebers

## v0.7.0-beta.7

### New Features
- Show Codex rate limit resets in the tray and popover ([#638](https://github.com/robinebers/openusage/pull/638)) by @robinebers
- Collapse the footer Customize button into a More menu ([#640](https://github.com/robinebers/openusage/pull/640)) by @robinebers
- Label the pace run-out time as "Limit in 3h 45m" ([#643](https://github.com/robinebers/openusage/pull/643)) by @robinebers
- Show a numeric projection in pace meter tooltips at reset ([#644](https://github.com/robinebers/openusage/pull/644)) by @robinebers

### Bug Fixes
- Resolve npx/npm/pnpm/yarn ccusage runners, not just bunx ([#643](https://github.com/robinebers/openusage/pull/643)) by @robinebers
- Follow nvm alias indirection when locating the ccusage runner ([#643](https://github.com/robinebers/openusage/pull/643)) by @robinebers
- Unify the Codex rate-limit-resets value across tray and popover ([#638](https://github.com/robinebers/openusage/pull/638)) by @robinebers
- Promote a ~0% projected-spare pace meter to red, not amber ([#639](https://github.com/robinebers/openusage/pull/639)) by @robinebers
- Anchor the footer More menu to a flipped view ([#640](https://github.com/robinebers/openusage/pull/640)) by @robinebers
- Guard against a second app instance (duplicate menu-bar icon) ([#637](https://github.com/robinebers/openusage/pull/637)) by @robinebers
- Use a deterministic lowest-PID tie-break in the single-instance guard ([#637](https://github.com/robinebers/openusage/pull/637)) by @robinebers

## v0.7.0-beta.6

### New Features
- Add Reduce Transparency setting for readability ([#629](https://github.com/robinebers/openusage/pull/629)) by @robinebers
- Drop global pin cap, keep two per provider ([#630](https://github.com/robinebers/openusage/pull/630)) by @robinebers

### Bug Fixes
- Only draw card border/frost when Reduce Transparency is on by @robinebers
- Enlarge header provider glyph to match the menu-bar strip by @robinebers

### Chores
- Align README with per-provider pin limit by @robinebers

## v0.7.0-beta.5

### New Features
- Build a universal binary so the app runs natively on both Apple Silicon and Intel Macs by @robinebers
- Support macOS 15 (Sequoia) and later, not only Tahoe ([#623](https://github.com/robinebers/openusage/pull/623)) by @robinebers

### Bug Fixes
- Enlarge provider glyphs in the menu-bar Text strip ([#627](https://github.com/robinebers/openusage/pull/627)) by @robinebers

### Chores
- Drop the unworkable macos-15 CI verify leg ([#623](https://github.com/robinebers/openusage/pull/623)) by @robinebers

## v0.7.0-beta.4

### Bug Fixes
- Show the full version, including the beta tag, in both the updater prompt and the app footer so they match by @robinebers

### Chores
- Add hero screenshot to README by @robinebers

---

### Changelog

**Full Changelog**: [v0.7.0-beta.3...v0.7.0-beta.4](https://github.com/robinebers/openusage/compare/v0.7.0-beta.3...v0.7.0-beta.4)

- [763306b](https://github.com/robinebers/openusage/commit/763306b) fix(version): show the full version (incl. -beta.N) in Sparkle and the app by @robinebers
- [a82e8b3](https://github.com/robinebers/openusage/commit/a82e8b3) docs: add hero screenshot to README by @robinebers

## v0.7.0-beta.3

### New Features
- Port the Tauri debug-logging system to the native app ([#615](https://github.com/robinebers/openusage/pull/615)) by @robinebers

### Bug Fixes
- Fix white flicker on screen switches with an offset pager ([#614](https://github.com/robinebers/openusage/pull/614)) by @robinebers
- Fix Codex/Devin usage bugs ([#612](https://github.com/robinebers/openusage/pull/612)) by @robinebers

### Refactor
- Settings: drop Refresh Every, move Style into Appearance as Menu Style ([#613](https://github.com/robinebers/openusage/pull/613)) by @robinebers
- Remove dead code, fix stale comments, dedupe HTTP status guard ([#619](https://github.com/robinebers/openusage/pull/619)) by @robinebers
- Remove dead code, DRY duplication, hot-path allocations ([#610](https://github.com/robinebers/openusage/pull/610)) by @robinebers

### Chores
- Add rollout guardrails, rename release skill to release-swift, show full version in app ([#621](https://github.com/robinebers/openusage/pull/621)) by @robinebers
- Remove dead self-referential links and screenshot placeholders ([#618](https://github.com/robinebers/openusage/pull/618)) by @robinebers
- Run dev build in place instead of installing a Preview app by @robinebers

---

### Changelog

**Full Changelog**: [v0.7.0-beta.2...v0.7.0-beta.3](https://github.com/robinebers/openusage/compare/v0.7.0-beta.2...v0.7.0-beta.3)

- [c80b034](https://github.com/robinebers/openusage/commit/c80b034) feat(logging): port the Tauri debug-logging system to the native app by @robinebers
- [9c7d95e](https://github.com/robinebers/openusage/commit/9c7d95e) Fix white flicker on screen switches with an offset pager (#614) by @robinebers
- [250b278](https://github.com/robinebers/openusage/commit/250b278) Fix Codex/Devin usage bugs; cut dead code, DRY dup, stale docs by @robinebers
- [da7c69c](https://github.com/robinebers/openusage/commit/da7c69c) Settings: drop Refresh Every, move Style into Appearance as Menu Style by @robinebers
- [524e07e](https://github.com/robinebers/openusage/commit/524e07e) refactor: remove dead code, fix stale comments, dedupe HTTP status guard by @robinebers
- [8bdaf61](https://github.com/robinebers/openusage/commit/8bdaf61) Refactor: remove dead code, DRY duplication, hot-path allocations by @robinebers
- [c44247a](https://github.com/robinebers/openusage/commit/c44247a) chore: add rollout guardrails, rename release skill, show full version by @robinebers
- [6a9645d](https://github.com/robinebers/openusage/commit/6a9645d) docs: remove dead self-referential links and screenshot placeholders by @robinebers
- [0ea6b97](https://github.com/robinebers/openusage/commit/0ea6b97) Run dev build in place instead of installing a Preview app by @robinebers
