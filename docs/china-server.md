# The China server: 轻伴's own Supabase on one Alibaba Cloud ECS

Tengbo picked this on 2026-12-06 over Alibaba's managed RDS Supabase ("为什么这个服务器这么贵啊": the managed one is
a whole database instance, about ¥176 a month and up after a free month). One 99 元/年 ECS (经济型 e, 2 vCPU, 2 GB,
40 GB, 3 Mbps, Hangzhou) does two jobs: it is the server the APP备案 asks for, and it runs a small Supabase for 轻伴.
The price of that: backups and updates are ours.

## What runs on it (`supabase/china/install.sh`)

No Docker: Docker Hub is not reachable from mainland China. Everything is a package or a single program.

| Piece | What | Where |
| --- | --- | --- |
| PostgreSQL | Ubuntu's own package, listens on localhost only | port 5432 |
| Supabase Auth (GoTrue) | the same sign-in server supabase.co runs, pinned version | 127.0.0.1:9999, `/auth/v1/` |
| PostgREST | the same data API, pinned version | 127.0.0.1:3000, `/rest/v1/` |
| Helper (`/opt/qingban/helper.py`, Python, no packages) | Supabase Auth's Send SMS hook → Alibaba 号码认证 `SendSmsVerifyCode` (signed with the RAM user `sms`); `delete-account`; `cheer-push` answers "sent 0" (no push in China yet) | 127.0.0.1:9100, `/functions/v1/` |
| Caddy | the front door on port 80 | `/auth/v1`, `/rest/v1`, `/functions/v1` |

The app's tables are the global ones (`supabase/schema.sql`, `friends.sql`, `push.sql`, `notification_copy.sql`,
`trend.sql`), read from the native branch. Phone sign-in: 6-digit code, valid 5 minutes, one text a minute per number,
at most 60 texts an hour for the whole server. Apple sign-in takes the iPhone's token for `app.bluemoon.fasting.cn`.
A copy of the database is made every night at 03:30 into `/var/backups/qingban` (14 kept).

Secrets stay on the server (`/etc/qingban/`, root and postgres only): the JWT secret, the two database passwords, the
SMS hook secret and the SMS AccessKey. The anon key the app uses is printed at the end of the install; it is public,
like the global one.

## Setting it up (Tengbo)

1. Buy the ECS: 99计划, 经济型e 2核2G, 华东1(杭州), Ubuntu 24.04, password login. In its security group, allow port 80.
2. ECS console → the instance → 远程连接 → Workbench, log in as root, paste:
   `curl -fsSL https://ghfast.top/https://raw.githubusercontent.com/KingTBO/Bluemoon/claude/project-thread-k4bkq4/supabase/china/install.sh -o install.sh || curl -fsSL https://raw.githubusercontent.com/KingTBO/Bluemoon/claude/project-thread-k4bkq4/supabase/china/install.sh -o install.sh; bash install.sh`
3. It ends with `CN_CLOUD_URL` and `CN_CLOUD_KEY`: put both into GitHub (Settings → Secrets and variables → Actions →
   Variables). The next 轻伴 build uses the server, and the sign-in gate switches on.
4. Texts: `bash install.sh sms`, then type the RAM user `sms`'s AccessKey ID and Secret, the signature name and the
   template code from the 号码认证 console (赠送签名/模板 for now). Never paste them into a chat.

## Before the store

- The address is plain `http://<ip>` for now. iOS needs HTTPS for a store build: a domain filed with 网站备案 (with the
  APP备案), a certificate, and Caddy on 443 (Caddy gets the certificate by itself once the domain points here).
- Our own 【轻伴】 signature needs a company; until then texts come from Alibaba's gifted signature.
- Updating Supabase Auth or PostgREST: change `AUTH_V` / `REST_V` in the script and run it again (data and secrets stay).

Tested in an Ubuntu 24.04 container (2026-12-06): install, phone code sent through a fake Alibaba endpoint (signed
request with PhoneNumber, SignName, TemplateCode, TemplateParam), wrong code refused, right code signs in, backup
written and read back only by its owner, Delete account removes the user and the backup.
