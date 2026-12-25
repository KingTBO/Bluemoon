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
| Helper (`/opt/qingban/helper.py`, Python, no packages) | Supabase Auth's Send SMS hook → Alibaba 号码认证 `SendSmsVerifyCode` (signed with the RAM user `sms`); `one-tap` (本机号码一键登录: the carrier token → `GetMobile` → the number signs in through Supabase Auth's phone code, caught in the hook instead of texted; `docs/china-edition.md`); `delete-account`; `cheer-push` answers "sent 0" (no push in China yet) | 127.0.0.1:9100, `/functions/v1/` |
| Caddy | the front door on port 80 | `/auth/v1`, `/rest/v1`, `/functions/v1` |

The app's tables are the global ones (`supabase/schema.sql`, `friends.sql`, `push.sql`, `notification_copy.sql`,
`trend.sql`), read from the native branch. Phone sign-in: 6-digit code, valid 5 minutes, one text a minute per number,
at most 60 texts an hour for the whole server. Apple sign-in takes the iPhone's token for `app.bluemoon.fasting.cn`.
A copy of the database is made every night at 03:30. Until `bash install.sh backup` has run it stays on the server's own
disk (`/var/backups/qingban`, 14 kept); after that it goes, encrypted, to an OSS bucket (see Backups below).

Secrets stay on the server (`/etc/qingban/`, root and postgres only): the JWT secret, the two database passwords, the
SMS hook secret and the SMS AccessKey. The anon key the app uses is printed at the end of the install; it is public,
like the global one.

## Setting it up (Tengbo)

1. Buy the ECS: 99计划, 经济型e 2核2G, 华东1(杭州), Ubuntu 24.04, password login. In its security group, allow ports 80 and 443.
2. ECS console → the instance → 远程连接 → Workbench, log in as root, paste:
   ```
   U=https://raw.githubusercontent.com/KingTBO/Bluemoon/claude/project-thread-k4bkq4/supabase/china/install.sh
   for p in https://gh-proxy.com/ https://ghfast.top/ ""; do curl -fsSL --connect-timeout 8 -o install.sh $p$U && break; done; bash install.sh
   ```
   (24 December 2026: GitHub itself resets the connection from Hangzhou and ghfast.top was gone. If gh-proxy.com fails too,
   `https://cdn.jsdelivr.net/gh/KingTBO/Bluemoon@<commit>/supabase/china/install.sh` and `BRANCH=<commit> bash install.sh`.)
3. It ends with `CN_CLOUD_URL` and `CN_CLOUD_KEY`: put both into GitHub (Settings → Secrets and variables → Actions →
   Variables). The next 轻伴 build uses the server, and the sign-in gate switches on.
4. Texts: `bash install.sh sms`, then type the RAM user `sms`'s AccessKey ID and Secret, the signature name and the
   template code from the 号码认证 console (赠送签名/模板 for now). Never paste them into a chat.

## Backups (Tengbo picked OSS, 2026-12-07)

Every night at 03:30 `/opt/qingban/backup.sh` dumps the database (`pg_dump -Fc`), encrypts it with
[age](https://age-encryption.org) for a key only Tengbo keeps (the server holds just the public half, so a copy cannot
be opened from the server or the bucket), and sends it to a private OSS bucket in Hangzhou over Alibaba's internal
network (`oss-cn-hangzhou-internal.aliyuncs.com`: free, and the data never leaves mainland China; never copy backups
abroad, PIPL). The uploader `/opt/qingban/oss.py` is plain Python with Alibaba's signature V4 (V1 is closed to new
buckets since 2025-09-01); its signatures were checked against Alibaba's own Python SDK (`alibabacloud-oss-v2` 1.4.2).
Log: `/var/log/qingban-backup.log`.

Setting it up (Tengbo, once):

1. OSS console (oss.console.aliyun.com) → 开通 → 创建 Bucket: a name such as `qingban-backup-<4 letters>`, 地域
   华东1（杭州）, 存储类型 标准存储, 本地冗余, 读写权限 **私有**, 版本控制 **开通** (an overwritten copy is kept).
2. That bucket → 数据管理 → 生命周期 → 创建规则: 前缀 `qingban/`, 文件过期 **25** 天后删除, and 历史版本 **1** 天后删除
   (文件碎片 7 天). With 版本控制 on, an expired file first becomes a 历史版本 and its own days start then, so the two add up; the
   rest is Alibaba's own delay of a day or two. An account deleted in the app must be gone from every copy within 30 days: the
   隐私政策 says so. (30 + 30, as this page said until 24 December 2026, would have kept copies for 60.) Leave 一键配置 alone.
3. RAM console → 用户 → 创建用户 `backup` (OpenAPI 调用访问 only), save its AccessKey yourself. 权限策略 → 创建权限策略 →
   脚本编辑, with your bucket name in place of BUCKET, then give it to `backup`. It can add and read copies, not delete:
   ```json
   {"Version":"1","Statement":[
    {"Effect":"Allow","Action":["oss:PutObject","oss:GetObject"],"Resource":["acs:oss:*:*:BUCKET/qingban/*"]},
    {"Effect":"Allow","Action":["oss:ListObjects"],"Resource":["acs:oss:*:*:BUCKET"]}]}
   ```
4. Workbench as root: fetch the script again (the `curl … -o install.sh` part of step 2 above, without `; bash install.sh`),
   then `bash install.sh backup`. Type the bucket name, Enter for cn-hangzhou, the `backup` AccessKey ID and Secret. It
   sends a first copy, then shows **the backup key** (`AGE-SECRET-KEY-1…`) once and deletes it from the server. Save that
   line in a password manager; never paste it into a chat. Without it nobody can open the backups.
5. Check it works: `bash install.sh restore`, paste the key. The newest copy is put into a separate database
   `qingban_check` and the number of accounts is printed; the app's data is not touched.

If the server is ever lost: new ECS, `bash install.sh`, `bash install.sh backup` with the same bucket and AccessKey
(on a new server this makes a new key for future copies; keep the old key for the old ones), then
`bash install.sh restore live`, paste the OLD key and type 恢复. Lost the key: delete `/etc/qingban/backup.env`, run `bash install.sh backup`
again for a new key; older copies stay unreadable and drop out within 30 days.

Cost: OSS standard storage about 0.09 元/GB/月, internal traffic free, a few requests a day; today's copies are well
under 1 MB each, so well under 1 元 a month (prices from Alibaba Cloud community pages, 2026; the console shows the real
price).

## Usage numbers (0.180.0)

The helper takes 轻伴's anonymous events at `/functions/v1/events` and crash reports at `/functions/v1/crash` (the app's
`lib/state/stats.dart`, list of events in docs/china-edition.md). It keeps only known event names, a 32-hex random id, the
app version, a plan id and one short word; anything else is dropped. Limits: 50 events a request, 1000 events and 5 crash
reports a day per phone. They go into schema `stats` (tables `events`, `crashes`), which the app's API (PostgREST, schema
public) cannot read. Events are kept 13 months, crash reports 90 days (cron 04:10). The nightly backup includes them.

To read them, in Workbench as root:

    bash install.sh stats        # the last 14 days
    bash install.sh stats 60     # the last 60 days

It shows each day (phones, setups, first fasts, fasts done, cheers), the path from setup to a second fast, every event,
the plans picked and how fasts ended, and the most frequent crashes. Running `bash install.sh` again (as after every
server change) creates the tables and the new helper; the data and secrets stay.

## Cheer notifications (0.181.0)

轻伴 has no Firebase. The app saves the iPhone's own push token (from Apple) with `save_push_token`, as Bluemoon does, and the
helper's `/functions/v1/cheer-push` sends each Cheer to Apple's push service itself (`api.push.apple.com`, HTTP/2 through
curl, a token signed ES256 with the team's push key through openssl). The rules match Bluemoon's Edge Function: wait 6.5 s
for Undo, only a fresh cheer that is still there, both still in the group, once per sender, friend and day (cheer_pushes),
only phones that allow it, words from notification_copy (cheer, cheer_b … cheer_e) or the built-in ones, sound
bm_cheer2.wav. A phone whose app was removed (410, or a bad token on both Apple services) is forgotten.

The key, once (Workbench, as root):

    bash install.sh push

It asks for the Key ID, the Team ID and the text of the .p8 file (developer.apple.com > Certificates, IDs & Profiles >
Keys; the key that has Apple Push Notifications service, the same one uploaded to Firebase for Bluemoon; a key works for
every app of the team). They are kept in /etc/qingban/apns.env and apns.p8, readable only by root and the helper. Never send
them in a chat. If the .p8 file is lost, make a new APNs key on that page (Apple shows it once) and run this again.
The helper's log (`journalctl -u qingban-helper`) says `cheer-push sent 1/1`, `no_phones`, `already_sent` and so on.

## Feedback (0.182.0)

Me > 意见反馈 sends a message to the helper's `/feedback` (kind, words, app version, phone model, language; never the account or any fast). It is kept in `stats.feedback` on this server for two years and never leaves China (PIPL).

    bash install.sh feedback        # the messages of the last 14 days, in Beijing time
    bash install.sh feedback 60     # the last 60 days
    bash install.sh slack           # once: paste the Slack webhook address (not in a chat)
    bash install.sh feishu          # once: the 飞书 group bot's webhook address and 签名校验 密钥 (not in a chat)

After `feishu` (0.192.1), every new message arrives at once as a card in the team's 飞书 group: type, 轻伴 · iPhone,
version, phone, language, how to reply (if they left one), then the words. 飞书 (feishu.cn, not Lark) keeps its data in
mainland China. In 飞书: make a group, 设置 > 群机器人 > 添加机器人 > 自定义机器人, tick 签名校验, then type the webhook
address and the 密钥 into `bash install.sh feishu` on the server; it sends a test card. Empty address = stop. The helper
sends in the background, so a slow 飞书 never holds up the app (the message is saved first); `/tmp/helper.log` or
`journalctl -u qingban-helper` show `feishu ok` or what 飞书 refused.

After `slack`, the team's channel (#feedback-bluemoon) gets one card each morning at 09:00 Beijing time with only the count of each type (Bug, Idea, Other), and only on days with new messages. The words themselves are read here.

## One-tap sign-in: is it working? (0.183.0)

    bash install.sh onetap        # the last 3 days; `bash install.sh onetap 14` for two weeks

It prints three things, with no phone numbers:

1. **Alibaba's answer to GetMobile** with a made-up token. "OK" means Alibaba took the request and only disliked the
   token (as it should). "NOT OK" names what is wrong (how we ask, no right to call GetMobile, a wrong key, Alibaba not
   reachable). "NOT SURE" is an answer the script doesn't know: send that line on. GetMobile takes **POST only**; until
   0.183.0 the helper asked with GET, Alibaba answered `UnsupportedHTTPMethod`, and no one-tap could finish (found by
   this very check on 2026-12-09; SendSmsVerifyCode is fine with GET). The HTTP method is part of the signature.
2. **Sign-ins**, newest first, Beijing time: "signed in by one-tap", "signed in with a text code" or "asked for a text
   code" (never finished), and "(new account)". Supabase Auth's log has no column for the way in, so a code asked for and
   used within three seconds counts as one-tap: no person reads and types a text that fast.
3. **The helper's own lines** about one-tap: `one-tap ok`, or `one-tap fail <step> <code> <why>` where the step is
   `number` (Alibaba would not turn the token into a number), `otp` or `verify` (Supabase Auth), or `hook`.

Limits since 0.183.0 (a friend's test in China, 2026-12-09, ended on the number sheet): Supabase Auth's own "one text a
minute per number" also stopped a one-tap that came within a minute of a text or of another one-tap, although one-tap
sends no text. That limit is now 1 s in Auth (`GOTRUE_SMS_MAX_FREQUENCY=1s`; `0s` silently means 60 s), and the helper
keeps the real rule where the texts are sent: one text a minute per number, and at most `SMS_HOUR_CAP` texts an hour in
all (300 unless /etc/qingban/sms.env says otherwise). One-tap is never counted. A refused text answers the hook with
HTTP 400 (a 429 would make Auth retry for a second and then say "unavailable").

## The website and HTTPS (0.306.0, after the 备案)

The 备案 was approved on 24 December 2026: website 沪ICP备2026072439号-1. The site and HTTPS went live the same day, 17:09 Beijing time. qingbanapp.com is served by this same server:
`supabase/china/site/` (plain HTML, 中文 only, no outside fonts, scripts or pictures) is copied to `/var/www/qingban`.
Shanghai cancels filings whose site stays closed, and the content must stay what was filed: a personal site about 轻伴, with
no shop, no forum and no paid services.

1. 云解析 DNS (Alibaba) for qingbanapp.com: three A records, 主机记录 `@`, `www` and `api`, all to the server's public address.
2. 安全组: 入方向 TCP 80 and 443 open to 0.0.0.0/0.
3. On the server, with the newest script (download it as above): `bash install.sh site`. It stops, changing nothing, while a name does not point
   here; then it copies the pages, writes `/etc/caddy/Caddyfile` and waits for the certificates (Caddy gets and renews them
   itself). The domain is remembered in `/etc/qingban/site.env`, so a plain `bash install.sh` keeps it.
4. GitHub Actions variable `CN_CLOUD_URL` = `https://api.qingbanapp.com` (set 24 December 2026; builds from then on use it). The plain
   `http://<ip>` address stays open for older test builds; close it once nobody has one.
5. 公安联网备案 at https://beian.mps.gov.cn within 30 days of the site opening, website and app each (Alibaba's 数据码 covers
   only the website: https://help.aliyun.com/zh/icp-filing/basic-icp-service/using-data-code-for-public-security-network-filing).
   The website's was approved on 25 December 2026: 沪公网安备31010602010883号, with the police badge (`gongan.png`, theirs, never
   redrawn) and a link to its record, in the footer of the three pages; it stays there as long as the site is up. The app's own
   comes within 30 days of its release. Never put the 数据码 in this repo.

To change the pages later: merge the change, then `bash install.sh site` again. The 隐私政策 must be changed in the same pull
request as anything that changes what 轻伴 collects, where it goes or how long it is kept.

## Before the store

- HTTPS: see "The website and HTTPS" above. A store build needs `CN_CLOUD_URL` to be the `https://` address.
- Our own 【轻伴】 signature needs a company; until then texts come from Alibaba's gifted signature.
- Updating Supabase Auth or PostgREST: change `AUTH_V` / `REST_V` in the script and run it again (data and secrets stay).

Tested in an Ubuntu 24.04 container (2026-12-06): install, phone code sent through a fake Alibaba endpoint (signed
request with PhoneNumber, SignName, TemplateCode, TemplateParam), wrong code refused, right code signs in, backup
written and read back only by its owner, Delete account removes the user and the backup.

The website and HTTPS tested the same way (2026-12-24, 0.306.0; `SITE_TLS=internal`, `SITE_DIR`, `DOMAIN` and names in
`/etc/hosts`; then run on the real server the same day): no DNS and refused settings change nothing; then pages, redirects, `/auth/v1`, `/rest/v1` and
`/functions/v1` answer over HTTPS and over the plain address; a second full install keeps the domain.

Backups tested the same way (2026-12-07): `bash install.sh backup` against a local stand-in for OSS that checks each
request's V4 signature; first copy sent, the key shown once and deleted (also after a first try that could not reach
OSS), `restore` into `qingban_check` (1 account back), a wrong key refused, `restore live` stops unless 恢复 is typed,
and after deleting the account `restore live` brought it back.

One-tap tested the same way (2026-12-07): with a fake Alibaba endpoint, a good token signs in 8613900008762 with no
text sent (session, user and refresh all work), a bad token and a missing token are refused, an ordinary code is still
texted, and a second one-tap within a minute gets Supabase's 429.

One-tap limits tested the same way (2026-12-09, 0.183.0): a bad token is refused with the step `number`; a one-tap signs
in; the same number again at once signs in; a text is sent; a one-tap right after that text signs in; a second text
within the minute is refused; with the hour's cap at 3 the fourth text is refused and one-tap still signs in;
`bash install.sh onetap` prints all three parts.
