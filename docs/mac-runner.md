# The iPhone builds on Tengbo's Mac

Since 0.189.1 (Tengbo, 2026-12-09: "Let's use my own mac") the iPhone jobs of "iPhone app" (`.github/workflows/ios.yml`) and "iPhone app (China edition)" (`.github/workflows/ios-cn.yml`) run on Tengbo's MacBook Pro, a GitHub Actions self-hosted runner, instead of GitHub's shared Macs, which queued and then cancelled every iPhone build on 2026-12-09. The jobs that only wait on Apple (`external`, TestFlight gate) stay on GitHub's Linux machines.

## Which Mac a job gets

A small first job, `mac` (`.github/workflows/mac-runner.yml`), picks the machine and writes its choice as a notice on the run:

- GitHub's Mac is the **Xcode 27 image** (`runs-on: xcode-27`, macOS 27 on Apple silicon, since 0.190.2), not `macos-latest`, which had Xcode 26.5: Apple warned (ITMS-90725) that from April 2027 uploads must be built with the iOS 27 SDK. Tengbo's Mac has Xcode 27.2, so both build with the iOS 27 SDK.
- A pull request from a **fork** always gets GitHub's Mac. The repository is public: a stranger's code must never run on Tengbo's laptop.
- **Run workflow** on "iPhone app" or "iPhone app (China edition)" has a `runner` choice (auto, mac, hosted) for that run only, to try the Mac while `IOS_RUNNER` says hosted.
- Repository variable `IOS_RUNNER` (Settings > Secrets and variables > Actions > Variables): unset or `auto` = the Mac when it is online, else GitHub's; `mac` = always the Mac; `hosted` = always GitHub's (for example while the Mac is away for a while).
- To see whether the Mac is online, `auto` needs the repository **secret** `RUNNER_STATUS_TOKEN`: a fine-grained personal access token for the Bluemoon repository only, with the one permission **Administration: Read-only** (GitHub's own token for a run cannot list runners). Without it `auto` always picks the Mac, and a job waits for the Mac to wake up (GitHub gives up after 24 hours), so set it for the awake/asleep switch below. If the token expires, the jobs go to the Mac and wait, the same way.

## The Mac

- Runner name `tengbo-macbook-pro`, labels `self-hosted, macOS, ARM64, bluemoon-mac`, installed in `~/actions-runner` (GitHub's official runner, checked against the release's SHA-256).
- It runs as Tengbo's user, as a login agent (`~/Library/LaunchAgents/actions.runner.KingTBO-Bluemoon.tengbo-macbook-pro.plist`), so it starts when he logs in and uses his Xcode (27.2), CocoaPods and Node from Homebrew. Flutter comes from the workflow (subosito/flutter-action, 3.47.9), not from FVM.
- Its PATH is set in `~/actions-runner/.path` (Homebrew first, no Android or FVM paths) and `~/actions-runner/.env` sets `LANG=en_US.UTF-8` for CocoaPods.
- One job at a time. A second iPhone job waits for the first (the signing jobs also wait their turn across both apps and every branch, step "Wait for our turn to sign", `mobile/tool/signing_lock.mjs`; a concurrency group used to do it but cancelled waiting uploads, 0.201.1).
- **Awake = the Mac, asleep = GitHub's Macs** (Tengbo, 2026-12-09: "if the screen is off, then we go github online, if most of the time when the laptop is on, then we go with laptop"). The Mac keeps its own sleep settings. While it is awake it is online and takes the jobs; once it sleeps (lid closed, or idle) it goes offline and, with `RUNNER_STATUS_TOKEN` set, the next jobs go to GitHub's Macs. A job that has started on the Mac keeps it awake until it ends: the runner's job-started hook (`~/actions-runner/hooks/job-started.sh`, set as `ACTIONS_RUNNER_HOOK_JOB_STARTED` in `~/actions-runner/.env`) runs `caffeinate -i`, and the job-completed hook (`hooks/job-completed.sh`, `ACTIONS_RUNNER_HOOK_JOB_COMPLETED`) stops it again (at most 90 minutes either way). Closing the lid still sleeps it, even mid-job; that job then finishes when the Mac wakes. GitHub notices a sleeping Mac within a few minutes, so a job picked in those first minutes waits for the next wake. To make the Mac take every job instead, keep it awake on the charger: `sudo pmset -c sleep 0` (`sudo pmset -c sleep 1` puts it back).
- **Signing** (since 0.190.1): Xcode makes a development certificate through the App Store Connect key and the workflow removes it again (`mobile/tool/asc_dev_certs.mjs`), as on GitHub's Macs. Its private key goes into the default keychain, and Tengbo's login keychain could not take it from the runner's background service ("User interaction is not allowed", the first 轻伴 upload on 2026-12-10). So on the Mac each upload makes `$RUNNER_TEMP/signing.keychain-db` with a random password, unlocks it, makes it the default and first in the search list, and the step "Put the Mac's keychains back" restores the default and the list and deletes it (`if: always()`). If a run is cut off mid-way (laptop shut), the job-started hook sets the login keychain back as the default before the next job. While an upload signs (a few minutes), new passwords Tengbo saves on the Mac would land in that run's keychain and be deleted with it; nothing else is affected.
- The China edition's simulator preview makes a small iPhone simulator and deletes it again at the end.

## Looking after it

From `~/actions-runner` in Terminal:

```bash
./svc.sh status          # running?
./svc.sh stop && ./svc.sh start
tail -f ~/Library/Logs/actions.runner.KingTBO-Bluemoon.tengbo-macbook-pro/*.log
```

GitHub's side: the repository > Settings > Actions > Runners shows it as Idle, Active or Offline.

The Mac does not use GitHub's Flutter cache (0.343.1): Flutter and the packages stay on its disk between jobs, and saving the cache from a home connection once took a build past its time limit (2.3 GB at 0.3 MB a second, 2027-01-01). The set-up steps in `ios.yml` and `ios-cn.yml` turn `cache` on only for GitHub's Macs; keep it so in a new Mac job.

The runner updates itself. Xcode builds leave caches in `~/Library/Developer/Xcode/DerivedData`; delete that folder now and then if the disk fills.

**To stop using the Mac** for a while, set `IOS_RUNNER` to `hosted`. **To remove it for good:** `./svc.sh stop && ./svc.sh uninstall`, then `./config.sh remove --token <token>` with a removal token from Settings > Actions > Runners > the runner > Remove, then delete `~/actions-runner`.
