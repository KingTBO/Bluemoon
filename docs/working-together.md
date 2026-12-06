# Working together: two people, two Claudes, one repository

Tengbo and a teammate each work with their own Claude (separate accounts) on this one GitHub repository. Each Claude only knows what is in the repository and what its own person tells it. Neither can see the other's chats or memory. These habits keep the two from stepping on each other.

## 1. The repository is the shared brain

- `CLAUDE.md`, `AGENTS.md` and `docs/` are the only rules both Claudes are sure to read. Claude Code loads `CLAUDE.md` (and the files it imports) by itself.
- When a rule or a decision changes, put it in `CLAUDE.md` or `AGENTS.md` **in the same pull request** as the change. A rule that only lives in one person's chat or Claude memory does not exist for the other Claude.
- Product and design decisions stay with Tengbo. If your Claude wants to change how something looks or works, it shows pictures of the options and Tengbo picks. It does not decide alone.

## 2. Claim the work before starting it

- One GitHub issue per task. Before starting, look at the open issues and pull requests, then assign the issue to yourself (or comment "taking this").
- Ask your Claude to do the same: "Check the open issues and pull requests first, then claim an issue before you start."
- If two tasks touch the same screen or file, talk first and do them one after the other.

## 3. One branch per task, never a shared branch

- Every task gets its own new branch, made from the latest native branch:
  `git fetch origin && git switch -c <your-branch> origin/claude/project-thread-k4bkq4`
- Never let two people (or two Claudes) push to the same branch. Claude's cloud sessions name their branches `claude/...`; a person working by hand can use their own prefix, such as `alex/fix-days-header`.
- Nobody pushes straight to `claude/project-thread-k4bkq4` or `main`. Everything goes in through a pull request.

## 4. Stay up to date

- Start from the latest native branch (above).
- Before you merge, bring the latest native branch into your branch (`git fetch origin && git merge origin/claude/project-thread-k4bkq4`), fix any conflicts, and run the tests again.
- A conflict at the top of `CHANGELOG.md` is normal: keep both entries, with the higher version on top.

## 5. Version numbers: the most common clash

- Two pull requests open at the same time often pick the same next number. Pick the next free number when you open the pull request (look at the native branch and at the open pull requests into it).
- If the other pull request merges first with the same number, yours renumbers: the four version files, the `## 0.x.y` heading in `CHANGELOG.md`, and the commit or pull request title.

## 6. Merging, one at a time

- Merge only when every check is green, including **TestFlight gate**. While Apple reviews the last iPhone build, nothing merges. So merges line up behind each other: say in the pull request when yours is ready, and merge one at a time.
- Every merge sends a new test build to all testers. Small changes that belong together can go out in one pull request.
- **Each person merges their own pull requests** (Tengbo, 2026-12-06). The teammate (Varun) and his Claude merge his pull requests themselves once every check is green, including **TestFlight gate**; no review from Tengbo is needed first. Tengbo's Claude does not merge the teammate's pull requests unless Tengbo asks for that one pull request. Product and design calls still go to Tengbo before building (section 1).

## 7. Accounts and secrets

- Each person uses their own accounts. Never paste a key, token or password into a chat, an issue, a pull request or a file.
- Access to App Store Connect, Google Play, Supabase, Firebase or Notion is given person by person by Tengbo, only where it is needed.
- After merging, each person adds their own line to the Notion Team change log under their own name.

## One-time setup

**Tengbo (owner):**

1. GitHub: the repository > **Settings** > **Collaborators** > **Add people**, add the teammate's GitHub account with **Write** access.
2. Optional, recommended: **Settings** > **Rules** > **Rulesets** > **New branch ruleset** for `claude/project-thread-k4bkq4` (and `main`): require a pull request before merging, and require the status checks to pass (Android app, TestFlight gate). Then nobody, and no Claude, can push to those branches by accident.
3. Share the Notion workspace (Team change log) with the teammate.

**Teammate:**

1. Accept the GitHub invitation.
2. In Claude, connect your own GitHub account, and pick this repository when you start a Claude Code session. Claude Code opens `main` (the website) by default, and `CLAUDE.md` lives on the native branch, so begin each session with: "Work from the branch `claude/project-thread-k4bkq4`: make your own branch from it and read `CLAUDE.md` first."
3. If you also use a Claude Project or chat (not Claude Code), add the file `bluemoon-context.md` that Tengbo sends you to the project's knowledge. Inside Claude Code, nothing is needed: it reads `CLAUDE.md` by itself.
4. First task: ask your Claude to read `CLAUDE.md` and `docs/working-together.md` and tell you back the rules in its own words. That checks it has them.
