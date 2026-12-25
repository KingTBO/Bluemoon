#!/usr/bin/env bash
# 轻伴 (China edition): its own small Supabase on one Alibaba Cloud ECS in mainland China (Tengbo picked the 99 元/年
# server, 2026-12-06). No Docker (Docker Hub is not reachable from mainland China): PostgreSQL from Ubuntu's own
# packages, Supabase Auth (GoTrue) and PostgREST as single programs, Caddy in front, and a small helper for texts
# (Alibaba 号码认证·短信认证, SendSmsVerifyCode) and Delete account. The app talks to it exactly as to supabase.co:
#   /auth/v1/*  -> Supabase Auth   /rest/v1/* -> PostgREST   /functions/v1/delete-account -> helper
# Run as root on a fresh Ubuntu 22.04/24.04, once (running it again keeps the secrets and the data):
#   bash install.sh
# It prints the two values for GitHub (CN_CLOUD_URL, CN_CLOUD_KEY) at the end. Texts start working after
#   bash install.sh sms      (asks for the RAM user's AccessKey, the signature and the template code)
# Backups to an OSS bucket (encrypted, nightly):  bash install.sh backup   (see the Backup section below)
# Cheer notifications to iPhones (Apple's push key):  bash install.sh push
# Revoke Sign in with Apple when an Apple account is deleted (App Review 5.1.1(v)):  bash install.sh siwa
# Send feedback messages (kept here, with the email or 微信号 of those who asked for a reply):  bash install.sh feedback   Each one to the team's 飞书 group:  bash install.sh feishu   A daily count of them to Slack:  bash install.sh slack
# The website qingbanapp.com and HTTPS for the app (api.qingbanapp.com), once the domain points here:  bash install.sh site
# Is 本机号码一键登录 healthy, and how did people sign in lately:  bash install.sh onetap
# Details: docs/china-server.md
set -euo pipefail
export PGOPTIONS="-c client_min_messages=warning"

AUTH_V=v2.180.0
REST_V=v12.2.12
BRANCH=${BRANCH:-claude/project-thread-k4bkq4}
ETC=/etc/qingban
OPT=/opt/qingban
SECRETS=$ETC/secrets.env
SKIP_DL=${SKIP_DL:-}      # tests: the programs are already in $OPT/bin
NO_SYSTEMD=${NO_SYSTEMD:-} # tests: start the services by hand
say() { printf '\n== %s\n' "$*"; }

fetch() { # url file: GitHub can be slow or blocked from mainland China, so mirrors come first
  # Mirrors first (github.com often crawls from China); a download slower than 20 KB/s for 30 s is dropped.
  # ghfast.top stopped answering on 2026-12-24. jsDelivr needs a commit in place of a branch name with a / in it: BRANCH=<commit>.
  local urls="https://gh-proxy.com/$1 https://ghfast.top/$1" u
  if [[ "$1" =~ ^https://raw.githubusercontent.com/([^/]+/[^/]+)/([0-9a-f]{40})/(.+)$ ]]; then
    urls="$urls https://cdn.jsdelivr.net/gh/${BASH_REMATCH[1]}@${BASH_REMATCH[2]}/${BASH_REMATCH[3]} https://fastly.jsdelivr.net/gh/${BASH_REMATCH[1]}@${BASH_REMATCH[2]}/${BASH_REMATCH[3]}"
  fi
  for u in $urls "$1"; do
    if curl -fL --retry 1 --connect-timeout 15 --speed-limit 20000 --speed-time 30 --max-time 600 -o "$2" "$u"; then return 0; fi
    echo "  (could not download from $(echo "$u" | cut -d/ -f3), trying another way)"
  done
  echo "Download failed: $1"; exit 1
}

public_ip() {
  curl -fs --max-time 5 http://100.100.100.200/latest/meta-data/eipv4 || curl -fs --max-time 5 http://100.100.100.200/latest/meta-data/public-ipv4 || curl -fs --max-time 10 https://ifconfig.me || echo 127.0.0.1
}

# Caddy: the app's three services by the plain address (test builds from before the domain use it), and, once
# bash install.sh site  has run (site.env holds DOMAIN), the website and api.<domain> over HTTPS. Caddy gets and renews
# the certificates by itself, and sends http:// to https:// for these names.
write_caddyfile() {
  local DOMAIN='' TLS='' api
  [ -f $ETC/site.env ] && . $ETC/site.env
  [ "${SITE_TLS:-}" = internal ] && TLS=$'\ttls internal\n' # tests: Caddy's own certificate, no Let's Encrypt
  api='	handle_path /auth/v1/* {
		reverse_proxy 127.0.0.1:9999
	}
	handle_path /rest/v1/* {
		reverse_proxy 127.0.0.1:3000
	}
	handle_path /functions/v1/* {
		reverse_proxy 127.0.0.1:9100
	}
	respond / "轻伴" 200'
  {
    printf ':80 {\n%s\n}\n' "$api"
    if [ -n "$DOMAIN" ]; then
      printf '\napi.%s {\n%s%s\n}\n' "$DOMAIN" "$TLS" "$api"
      printf '\nwww.%s {\n%s\tredir https://%s{uri} permanent\n}\n' "$DOMAIN" "$TLS" "$DOMAIN"
      printf '\n%s {\n%s\troot * /var/www/qingban\n\tencode gzip\n\theader X-Content-Type-Options nosniff\n\theader Referrer-Policy no-referrer\n\theader Cache-Control "max-age=600"\n\tfile_server\n}\n' "$DOMAIN" "$TLS"
    fi
  } > /etc/caddy/Caddyfile
}

# The website's pages (supabase/china/site), swapped in only when all of them arrived
SITE_FILES="index.html style.css icon.png moon.png gongan.png privacy/index.html terms/index.html"
site_files() {
  local t f; t=$(mktemp -d)
  mkdir -p "$t/privacy" "$t/terms"
  for f in $SITE_FILES; do
    if [ -n "${SITE_DIR:-}" ]; then cp "$SITE_DIR/$f" "$t/$f"
    else fetch "https://raw.githubusercontent.com/KingTBO/Bluemoon/$BRANCH/supabase/china/site/$f" "$t/$f"; fi
  done
  mkdir -p /var/www/qingban; cp -r "$t"/. /var/www/qingban/; rm -rf "$t"
  chmod -R u=rwX,go=rX /var/www/qingban
}

# The website and HTTPS (after the 备案, 2026-12-24): qingbanapp.com with 隐私政策 and 用户协议, api.qingbanapp.com for the app.
#   bash install.sh site
# Safe to run again (it then only brings the newest pages). Nothing changes until the three names point at this server.
if [ "${1:-}" = site ]; then
  [ -f $ETC/anon.key ] || { echo "Run  bash install.sh  first."; exit 1; }
  DOMAIN=${DOMAIN:-qingbanapp.com}
  IP=${PUBLIC_IP:-$(public_ip)}
  say "1/3 Do the names point at this server ($IP)?"
  bad=
  for h in "$DOMAIN" "www.$DOMAIN" "api.$DOMAIN"; do
    got=$(getent ahostsv4 "$h" | awk '{print $1}' | sort -u | tr '\n' ' ' || true); got=${got% }
    if [ "$got" = "$IP" ]; then echo "  $h ok"; else echo "  $h -> ${got:-nothing yet}"; bad=1; fi
  done
  if [ -n "$bad" ]; then
    echo; echo "Not yet, and nothing was changed. In Alibaba's 云解析 DNS add three A records for $DOMAIN, 主机记录 @, www and api, 记录值 $IP."
    echo "Then wait ten minutes and run  bash install.sh site  again."; exit 1
  fi
  say "2/3 The pages"
  site_files
  OLD=$(mktemp); cp /etc/caddy/Caddyfile "$OLD"
  HAD=; [ -f $ETC/site.env ] && HAD=1
  echo "DOMAIN=$DOMAIN" > $ETC/site.env
  write_caddyfile
  back() { cp "$OLD" /etc/caddy/Caddyfile; [ -n "$HAD" ] || rm -f $ETC/site.env; }
  if ! caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile >/tmp/caddy-check.log 2>&1; then
    back; tail -5 /tmp/caddy-check.log; echo "The new settings are not valid, so the old ones stay."; exit 1
  fi
  caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile >/tmp/caddy-check.log 2>&1 || {
    back; tail -5 /tmp/caddy-check.log; echo "Caddy did not take the new settings, so the old ones stay."; exit 1; }
  say "3/3 HTTPS (the first certificate can take a minute or two)"
  K=; [ "${SITE_TLS:-}" = internal ] && K=-k
  try() { curl -s $K --noproxy '*' -o /dev/null -w '%{http_code}' --max-time 10 --resolve "$1:443:127.0.0.1" "${@:3}" "https://$1$2" || true; }
  web= api=
  for i in $(seq "${SITE_TRIES:-36}"); do
    web=$(try "$DOMAIN" /privacy/); api=$(try "api.$DOMAIN" /auth/v1/settings -H "apikey: $(cat $ETC/anon.key)")
    [ "$web$api" = 200200 ] && break
    sleep 5
  done
  echo "  https://$DOMAIN/privacy/ answered $web, https://api.$DOMAIN answered $api (200 is right)"
  if [ "$web$api" != 200200 ]; then
    echo; echo "No certificate yet. Is port 443 open in the 安全组 (入方向, TCP 443, 0.0.0.0/0), and port 80 too?"
    echo "Caddy keeps trying by itself. Test builds still work as before. What it says:"
    journalctl -u caddy -n 200 --no-pager 2>/dev/null | grep -i "error" | tail -5 | cut -c1-400 || true
    exit 1
  fi
  echo; echo "Done: https://$DOMAIN is open. Now change this one in GitHub (Settings > Secrets and variables > Actions > Variables):"
  echo "  CN_CLOUD_URL = https://api.$DOMAIN"
  exit 0
fi

# 轻伴's anonymous usage numbers (Tengbo, 2026-12-09; the app's state/stats.dart): read them here, nothing leaves China.
#   bash install.sh stats        the last 14 days     bash install.sh stats 60     the last 60 days
if [ "${1:-}" = stats ]; then
  DAYS=${2:-14}; case "$DAYS" in ''|*[!0-9]*) echo "Usage: bash install.sh stats [days]"; exit 1;; esac
  su postgres -c "psql -q -v days=$DAYS" <<'SQL'
\pset footer off
\echo
\echo '== Each day (Beijing time)'
select d as "day", count(distinct install) as "phones", count(*) filter (where event = 'setup_done') as "set up",
       count(*) filter (where event = 'fast_start_first') as "1st fast", count(*) filter (where event = 'fast_end') as "fasts done",
       count(*) filter (where event = 'cheer_send') as "cheers"
from (select (at at time zone 'Asia/Shanghai')::date as d, install, event from stats.events
      where at > now() - make_interval(days => :days)) e
group by d order by d desc;
\echo
\echo '== From setup to a second fast (phones set up in this period)'
with s as (select distinct install from stats.events where event = 'setup_done' and at > now() - make_interval(days => :days))
select count(*) as "set up",
       count(*) filter (where exists (select 1 from stats.events e where e.install = s.install and e.event = 'fast_start_first')) as "started 1st",
       count(*) filter (where exists (select 1 from stats.events e where e.install = s.install and e.event = 'fast_end_first')) as "finished 1st",
       count(*) filter (where exists (select 1 from stats.events e where e.install = s.install and e.event = 'fast_end_first' and e.detail = 'goal')) as "1st to goal",
       count(*) filter (where exists (select 1 from stats.events e where e.install = s.install and e.event = 'fast_start_second')) as "started 2nd"
from s;
\echo
\echo '== Every event in this period'
select event, count(*) as "times", count(distinct install) as "phones" from stats.events
where at > now() - make_interval(days => :days) group by event order by 2 desc;
\echo
\echo '== Plans picked at setup, and how fasts ended'
select event, coalesce(plan, '-') as plan, coalesce(detail, '-') as how, count(*) as "times" from stats.events
where event in ('setup_done', 'fast_end') and at > now() - make_interval(days => :days) group by 1, 2, 3 order by 1, 4 desc;
\echo
\echo '== Crashes (most frequent first)'
select count(*) as "times", count(distinct install) as "phones", max(app) as "newest app", left(split_part(message, E'\n', 1), 100) as "error"
from stats.crashes where at > now() - make_interval(days => :days) group by 4 order by 1 desc limit 15;
SQL
  exit 0
fi

# 轻伴's Send feedback messages (0.182.0, Me > 关于 > 意见反馈): kept here only, nothing leaves China.
#   bash install.sh feedback        the last 14 days     bash install.sh feedback 60     the last 60 days
if [ "${1:-}" = feedback ]; then
  DAYS=${2:-14}; case "$DAYS" in ''|*[!0-9]*) echo "Usage: bash install.sh feedback [days]"; exit 1;; esac
  su postgres -c "psql -q -v days=$DAYS" <<'SQL'
\pset footer off
\pset format wrapped
\echo
\echo '== Feedback (newest first, Beijing time)'
select id as "no", to_char(at at time zone 'Asia/Shanghai', 'MM-DD HH24:MI') as "when", kind, app, device,
       coalesce(reply, '') as "reply to", text
from stats.feedback where at > now() - make_interval(days => :days) order by at desc;
SQL
  exit 0
fi

# A count of new 轻伴 feedback, never the words, posted to the team's Slack each morning (09:00 Beijing) when there is any.
# The words stay in China (PIPL); read them with  bash install.sh feedback.   bash install.sh slack   asks for the
# channel's incoming webhook address (kept on this server only; run it again with an empty answer to stop).
if [ "${1:-}" = slack ]; then
  read -rp "Slack incoming webhook address (https://hooks.slack.com/services/...), empty to stop: " HOOK
  if [ -z "$HOOK" ]; then rm -f $ETC/slack.env /etc/cron.d/qingban-feedback; echo "Stopped."; exit 0; fi
  case "$HOOK" in https://hooks.slack.com/services/*) ;; *) echo "That doesn't look like a Slack webhook address."; exit 1;; esac
  umask 077; printf 'HOOK=%s\n' "$HOOK" > $ETC/slack.env; chown root:postgres $ETC/slack.env; chmod 640 $ETC/slack.env
  cat > $OPT/feedback-count.sh <<'SH'
#!/bin/sh
. /etc/qingban/slack.env
# 轻伴's words stay in China (PIPL): Slack gets the same kind of card as Bluemoon's, with counts only
C=$(psql -qAt -F' ' -c "select count(*) filter (where kind='bug'), count(*) filter (where kind='idea'), count(*) filter (where kind='other'), count(*) filter (where reply is not null) from stats.feedback where at > now() - interval '1 day'")
set -- $C
B=${1:-0}; I=${2:-0}; O=${3:-0}; R=${4:-0}
[ $((B + I + O)) -gt 0 ] || exit 0
curl -fsS -m 20 -H 'Content-Type: application/json' "$HOOK" -d @- >/dev/null <<JSON
{"text":"轻伴: $((B + I + O)) new feedback in the last day","blocks":[
 {"type":"header","text":{"type":"plain_text","text":"🇨🇳 轻伴 · feedback in the last day","emoji":true}},
 {"type":"section","fields":[
  {"type":"mrkdwn","text":"*🐞 Bug*\n$B"},{"type":"mrkdwn","text":"*💡 Idea*\n$I"},{"type":"mrkdwn","text":"*💬 Other*\n$O"},
  {"type":"mrkdwn","text":"*App*\n轻伴 · iPhone"},{"type":"mrkdwn","text":"*Asked for a reply*\n$R"}]},
 {"type":"context","elements":[{"type":"mrkdwn","text":"The messages stay on the China server (PIPL). Read them there: bash install.sh feedback"}]},
 {"type":"divider"}]}
JSON
SH
  chmod 755 $OPT/feedback-count.sh
  echo "0 1 * * * postgres $OPT/feedback-count.sh" > /etc/cron.d/qingban-feedback  # 01:00 UTC = 09:00 Beijing
  echo "Done: a count of new feedback goes to Slack each morning at 09:00 Beijing time (only when there is some)."
  exit 0
fi

# Each new 轻伴 feedback as a card in the team's 飞书 group, the moment it arrives (0.192.1). In 飞书: the group >
# 设置 > 群机器人 > 添加机器人 > 自定义机器人, tick 签名校验; then run  bash install.sh feishu  and paste its webhook address
# and 密钥 here (typed on the server only, never in a chat). Empty address = stop. Sends a test card.
if [ "${1:-}" = feishu ]; then
  grep -q feishu_send $OPT/helper.py 2>/dev/null || { echo "Run  bash install.sh  first (it brings the 飞书 code), then this again."; exit 1; }
  read -rp "飞书 webhook address (https://open.feishu.cn/open-apis/bot/v2/hook/...), empty to stop: " HOOK
  if [ -z "$HOOK" ]; then rm -f $ETC/feishu.env; echo "Stopped: feedback no longer goes to 飞书."; exit 0; fi
  case "$HOOK" in https://open.feishu.cn/open-apis/bot/v2/hook/*) ;;
    https://open.larksuite.com/*) echo "That is Lark (outside China). Use a 飞书 (feishu.cn) group so the words stay in China."; exit 1;;
    *) echo "That doesn't look like a 飞书 bot address."; exit 1;; esac
  case "$HOOK" in *[!A-Za-z0-9:/._-]*) echo "That doesn't look like a 飞书 bot address."; exit 1;; esac
  read -rsp "密钥 from 签名校验 (not shown while you type; empty if you didn't tick it): " SECRET; echo
  case "$SECRET" in *[[:space:]]*) echo "The 密钥 has no spaces. Copy it again."; exit 1;; esac
  umask 077; printf 'HOOK=%s\nSECRET=%s\n' "$HOOK" "$SECRET" > $ETC/feishu.env
  chown root:postgres $ETC/feishu.env; chmod 640 $ETC/feishu.env
  R=$(cd $OPT && python3 -c "import helper; print(helper.feishu_send(helper.feishu_card('other', '这是一条测试：以后每条轻伴的意见反馈都会这样出现在这里。', '', '', 'zh', '')))" | tail -1)
  case "$R" in ok) echo "Done: a test card is in the 飞书 group. Every new 轻伴 feedback will arrive there.";;
    *) echo "飞书 said: $R  Check the address and the 密钥 (19021 = the signature didn't match), then run this again.";; esac
  exit 0
fi

# 轻伴's Cheer notifications (0.181.0): the server sends them straight to Apple's push service with the team's push key
# (the .p8 file from developer.apple.com > Keys, the same key Bluemoon's Firebase uses). Asked here, kept on this server only.
#   bash install.sh push
if [ "${1:-}" = push ]; then
  read -rp "Key ID (10 letters/digits, next to the key on developer.apple.com > Keys): " KID
  read -rp "Team ID (10 letters/digits, top right on developer.apple.com > Membership): " TEAM
  echo "Open the .p8 file in a text editor, copy everything (from -----BEGIN PRIVATE KEY----- to -----END PRIVATE KEY-----),"
  echo "paste it here and press Enter (it is not shown again, never send it in a chat):"
  P8=""
  while IFS= read -r line; do
    P8="$P8$line"$'\n'
    case "$line" in *"END PRIVATE KEY"*) break;; esac
  done
  case "$KID$TEAM" in *[!A-Za-z0-9]*) echo "Key ID and Team ID are letters and digits only."; exit 1;; esac
  [ ${#KID} -eq 10 ] && [ ${#TEAM} -eq 10 ] || { echo "Key ID and Team ID are 10 characters each."; exit 1; }
  umask 077
  printf '%s' "$P8" > $ETC/apns.p8
  if ! openssl pkey -in $ETC/apns.p8 -noout 2>/dev/null; then rm -f $ETC/apns.p8; echo "That is not a .p8 key. Nothing saved."; exit 1; fi
  cat > $ETC/apns.env <<EOF
APNS_KEY_ID=$KID
APNS_TEAM_ID=$TEAM
APNS_TOPIC=app.bluemoon.fasting.cn
EOF
  chown root:postgres $ETC/apns.p8 $ETC/apns.env; chmod 640 $ETC/apns.p8 $ETC/apns.env
  systemctl restart qingban-helper 2>/dev/null || true
  echo "Saved. Cheers now go to friends' iPhones (they allow notifications in 轻伴 the first time they open Friends)."
  exit 0
fi

# Sign in with Apple on deleting an account (App Review 5.1.1(v), 0.251.1): Apple asks that Apple's tokens are revoked
# when an Apple account is deleted. That takes a key with "Sign in with Apple" turned on (developer.apple.com > Keys; it
# may be the same key as the push key if both services are ticked). Asked here, kept on this server only.
#   bash install.sh siwa
if [ "${1:-}" = siwa ]; then
  read -rp "Key ID (10 letters/digits, next to the key on developer.apple.com > Keys): " KID
  read -rp "Team ID (10 letters/digits, top right on developer.apple.com > Membership): " TEAM
  echo "Open the .p8 file in a text editor, copy everything (from -----BEGIN PRIVATE KEY----- to -----END PRIVATE KEY-----),"
  echo "paste it here and press Enter (it is not shown again, never send it in a chat):"
  P8=""
  while IFS= read -r line; do
    P8="$P8$line"$'\n'
    case "$line" in *"END PRIVATE KEY"*) break;; esac
  done
  case "$KID$TEAM" in *[!A-Za-z0-9]*) echo "Key ID and Team ID are letters and digits only."; exit 1;; esac
  [ ${#KID} -eq 10 ] && [ ${#TEAM} -eq 10 ] || { echo "Key ID and Team ID are 10 characters each."; exit 1; }
  umask 077
  printf '%s' "$P8" > $ETC/siwa.p8
  if ! openssl pkey -in $ETC/siwa.p8 -noout 2>/dev/null; then rm -f $ETC/siwa.p8; echo "That is not a .p8 key. Nothing saved."; exit 1; fi
  cat > $ETC/siwa.env <<EOF
SIWA_KEY_ID=$KID
SIWA_TEAM_ID=$TEAM
SIWA_CLIENT_ID=app.bluemoon.fasting.cn
EOF
  chown root:postgres $ETC/siwa.p8 $ETC/siwa.env; chmod 640 $ETC/siwa.p8 $ETC/siwa.env
  systemctl restart qingban-helper 2>/dev/null || true
  echo "Saved. Deleting an Apple account now also revokes Apple's sign-in for 轻伴."
  exit 0
fi

# A sign-in for Apple's reviewers (TestFlight external testing and the App Store review): 轻伴 needs a mainland China
# mobile number before anything else, and a reviewer has none. Supabase Auth's test numbers take one fixed code and send
# no text (the hook and Alibaba are never asked). Pick a number nobody uses and a 6-digit code here, then type the same two
# into App Store Connect > 轻伴 > TestFlight > Test Information (Sign-in required). Kept on this server only.
#   bash install.sh review       set or change it
#   bash install.sh review off   remove it
if [ "${1:-}" = review ]; then
  if [ "${2:-}" = off ]; then
    rm -f $ETC/review.env; sed -i '/^GOTRUE_SMS_TEST_OTP=/d' $ETC/auth.env
  else
    read -rp "Reviewer's phone number (11 digits, without +86, e.g. one starting 1999 that nobody uses): " NUM
    read -rsp "Its sign-in code (6 digits, hidden): " CODE; echo
    NUM=$(printf '%s' "$NUM" | tr -cd '0-9'); case "$NUM" in 86???????????) NUM=${NUM#86};; esac  # spaces, +86, a pasted return
    CODE=$(printf '%s' "$CODE" | tr -cd '0-9')
    case "$NUM" in 1[3-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;; *) echo "That is not an 11-digit mainland number starting with 13-19."; exit 1;; esac
    case "$CODE" in [0-9][0-9][0-9][0-9][0-9][0-9]) ;; *) echo "The code is 6 digits."; exit 1;; esac
    umask 077
    echo "GOTRUE_SMS_TEST_OTP=86$NUM:$CODE" > $ETC/review.env
    chown root:postgres $ETC/review.env; chmod 640 $ETC/review.env
    sed -i '/^GOTRUE_SMS_TEST_OTP=/d' $ETC/auth.env; cat $ETC/review.env >> $ETC/auth.env
  fi
  if [ -z "$NO_SYSTEMD" ]; then systemctl restart qingban-auth; fi
  if [ -f $ETC/review.env ]; then
    echo "Saved. In 轻伴, number $NUM signs in with that code, no text is sent. Put both in App Store Connect > 轻伴 >"
    echo "TestFlight > Test Information > Sign-in required (number: $NUM, password: the code)."
  else echo "Removed: the reviewer's number is an ordinary number again."; fi
  exit 0
fi

# 本机号码一键登录, is it healthy?  bash install.sh onetap [days]
#  1. asks Alibaba to turn a made-up token into a number: it must refuse the token itself, which shows that the keys,
#     the RAM user's rights (dypns:GetMobile) and the way to Alibaba are all fine;
#  2. lists the sign-ins Supabase Auth saw (Beijing time): "one-tap" came through the helper, "text code" from a phone;
#  3. shows the helper's own one-tap notes. No phone number is printed anywhere.
if [ "${1:-}" = onetap ]; then
  DAYS=${2:-3}; case "$DAYS" in ''|*[!0-9]*) echo "Usage: bash install.sh onetap [days]"; exit 1;; esac
  say "1/3 Alibaba (GetMobile with a made-up token)"
  python3 - <<'PY'
import sys
sys.path.insert(0, '/opt/qingban')
import helper
r, err = helper.ali_rpc({'Action': 'GetMobile', 'AccessToken': 'qingban-check-not-a-real-token'}, 'POST')
err = helper.plain(err or 'Alibaba accepted a made-up token?')
low = err.lower()
# "OK" only when Alibaba's complaint is about the token itself; anything it says about how we asked is not OK
# (0.183.0's first try called "UnsupportedHTTPMethod" OK: the real reason one-tap never signed anyone in)
if 'not set up' in low or 'unreachable' in low:
    print('NOT OK:', err)
elif any(w in low for w in ('signature', 'accesskey', 'forbidden', 'permission', 'unauthorized', 'notopen', 'not open', 'inactive', 'arrear', 'overdue', 'unsupported', 'method', 'http ', 'throttl', 'limit', 'timestamp', 'nonce', 'version', 'action')):
    print('NOT OK (how we ask, the keys, their rights or the service itself):', err)
elif any(w in low for w in ('token', 'parameter', 'param', 'illegal', 'invalid', 'expire')):
    print('OK: Alibaba took the request and refused only the made-up token ->', err)
else:
    print('NOT SURE, send this line to Claude ->', err)
PY
  say "2/3 Sign-ins in the last $DAYS days (Beijing time)"
  su postgres -c "psql -q -v days=$DAYS" <<'SQL'
\pset footer off
-- a code asked for and used within 3 seconds is the helper's doing (one-tap); a person types slower than that
with e as (
  select created_at, payload->>'action' as a,
         lag(created_at) over w as before, lead(created_at) over w as after, lead(payload->>'action') over w as next
  from auth.audit_log_entries
  where created_at > now() - make_interval(days => :days) and payload->>'action' not in ('token_refreshed', 'token_revoked')
  window w as (partition by payload->>'actor_id' order by created_at)
)
select to_char(created_at at time zone 'Asia/Shanghai', 'MM-DD HH24:MI:SS') as "when",
       case when a in ('login', 'user_signedup') then
              case when created_at - before < interval '3 seconds' then 'signed in by one-tap' else 'signed in with a text code' end
              || case when a = 'user_signedup' then ' (new account)' else '' end
            when a like '%requested' then 'asked for a text code'
            else a end as "what"
from e
where not (a like '%requested' and next in ('login', 'user_signedup') and after - created_at < interval '3 seconds')
order by created_at desc limit 60;
SQL
  say "3/3 The helper's one-tap notes"
  (journalctl -u qingban-helper --since "-$DAYS days" --no-pager -o short-iso 2>/dev/null || cat /tmp/helper.log 2>/dev/null) | grep 'one-tap' | tail -40 || echo "(none yet: notes start with this version)"
  exit 0
fi

if [ "${1:-}" = sms ]; then
  read -rp "RAM user AccessKey ID: " AK
  read -rsp "RAM user AccessKey Secret (hidden): " SK; echo
  read -rp "Signature name (签名名称, e.g. 速通互联验证码): " SIGN
  read -rp "Template code (模板CODE, e.g. 100001): " TPL
  umask 077
  cat > $ETC/sms.env <<EOF
ALI_AK=$AK
ALI_SK=$SK
SMS_SIGN=$SIGN
SMS_TEMPLATE=$TPL
EOF
  chown root:postgres $ETC/sms.env; chmod 640 $ETC/sms.env
  systemctl restart qingban-helper
  echo "Saved. Texts now go through Alibaba. Try signing in on the phone."
  exit 0
fi

# --- Backup to Alibaba OSS (Tengbo picked it, 2026-12-07) -------------------------------------------------------
# Every night at 03:30 the database is dumped, encrypted with age for a key only the owner keeps, and sent to a
# private OSS bucket in the same region (internal network: free, and the data stays in mainland China).
#   bash install.sh backup           asks for the bucket and the RAM user's AccessKey, makes the key, sends a first copy
#   bash install.sh restore          test: newest copy into a separate database qingban_check, live data untouched
#   bash install.sh restore live     puts the newest copy back as the live data (asks first)
backup_files() {
  cat > $OPT/oss.py <<'PY'
#!/usr/bin/env python3
# 轻伴: a tiny Alibaba Cloud OSS client for the backups (signature V4, python3 only, nothing to install).
#   oss.py put FILE KEY | oss.py list PREFIX | oss.py get KEY FILE
import datetime, hashlib, hmac, os, sys, urllib.error, urllib.parse, urllib.request
import xml.etree.ElementTree as ET

def env(path):
    out = {}
    for line in open(path, encoding='utf-8'):
        if '=' in line and not line.startswith('#'):
            k, v = line.rstrip('\n').split('=', 1)
            out[k] = v
    return out

def q(s, safe='-_.~'):
    return urllib.parse.quote(s, safe=safe)

def signed(c, method, key='', query=None, headers=None, now=None):
    """Headers for one request, signed the V4 way (help.aliyun.com: recommend-to-use-signature-version-4)."""
    query, headers = dict(query or {}), dict(headers or {})
    now = now or datetime.datetime.now(datetime.timezone.utc)
    day, stamp = now.strftime('%Y%m%d'), now.strftime('%Y%m%dT%H%M%SZ')
    headers['x-oss-date'] = stamp
    headers['x-oss-content-sha256'] = 'UNSIGNED-PAYLOAD'
    signed_h = {k.lower(): str(v).strip() for k, v in headers.items()
                if k.lower().startswith('x-oss-') or k.lower() in ('content-type', 'content-md5')}
    canon = '\n'.join([
        method,
        '/' + c['OSS_BUCKET'] + '/' + q(key, safe='-_.~/'),
        '&'.join(sorted(q(k) + ('=' + q(v) if v != '' else '') for k, v in query.items())),
        ''.join(f'{k}:{signed_h[k]}\n' for k in sorted(signed_h)),
        '',
        'UNSIGNED-PAYLOAD'])
    scope = f"{day}/{c['OSS_REGION']}/oss/aliyun_v4_request"
    to_sign = '\n'.join(['OSS4-HMAC-SHA256', stamp, scope, hashlib.sha256(canon.encode()).hexdigest()])
    k = ('aliyun_v4' + c['OSS_SK']).encode()
    for part in (day, c['OSS_REGION'], 'oss', 'aliyun_v4_request'):
        k = hmac.new(k, part.encode(), hashlib.sha256).digest()
    sig = hmac.new(k, to_sign.encode(), hashlib.sha256).hexdigest()
    headers['Authorization'] = f"OSS4-HMAC-SHA256 Credential={c['OSS_AK']}/{scope},Signature={sig}"
    return headers

def call(c, method, key='', query=None, headers=None, body=None):
    url = f"https://{c['OSS_BUCKET']}.{c['OSS_ENDPOINT']}/{q(key, safe='-_.~/')}"
    if c.get('OSS_TEST_URL'):  # tests only: a local stand-in for OSS, bucket in the path
        url = f"{c['OSS_TEST_URL']}/{c['OSS_BUCKET']}/{q(key, safe='-_.~/')}"
    if query:
        url += '?' + '&'.join(q(k) + ('=' + q(v) if v != '' else '') for k, v in query.items())
    req = urllib.request.Request(url, data=body, method=method, headers=signed(c, method, key, query, headers))
    try:
        return urllib.request.urlopen(req, timeout=600)
    except urllib.error.HTTPError as e:
        info = e.read().decode('utf-8', 'replace')
        code = (ET.fromstring(info).findtext('Code') if info.startswith('<') else '') or ''
        msg = (ET.fromstring(info).findtext('Message') if info.startswith('<') else info) or ''
        sys.exit(f'OSS said {e.code} {code}: {msg}')
    except (urllib.error.URLError, OSError) as e:
        sys.exit(f'Could not reach OSS at {url.split("/")[2]}: {e}')

def main(a):
    c = env(os.environ.get('BACKUP_ENV', '/etc/qingban/backup.env'))
    if a[:1] == ['put'] and len(a) == 3:
        with open(a[1], 'rb') as f:
            call(c, 'PUT', a[2], headers={'Content-Type': 'application/octet-stream',
                                         'Content-Length': str(os.path.getsize(a[1]))}, body=f)
        print(f'sent {a[2]} ({os.path.getsize(a[1]) // 1024 + 1} KB)')
    elif a[:1] == ['list'] and len(a) == 2:
        token, keys = None, []
        while True:
            query = {'list-type': '2', 'prefix': a[1], 'max-keys': '1000'}
            if token: query['continuation-token'] = token
            root = ET.fromstring(call(c, 'GET', query=query).read())
            ns = root.tag[:root.tag.index('}') + 1] if root.tag.startswith('{') else ''
            keys += [(x.findtext(ns + 'Key'), x.findtext(ns + 'Size')) for x in root.iter(ns + 'Contents')]
            token = root.findtext(ns + 'NextContinuationToken')
            if root.findtext(ns + 'IsTruncated') != 'true' or not token: break
        for k, size in sorted(keys): print(k, size)
    elif a[:1] == ['get'] and len(a) == 3:
        r = call(c, 'GET', a[1])
        with open(a[2], 'wb') as f:
            while chunk := r.read(1 << 20): f.write(chunk)
    else:
        sys.exit('usage: oss.py put FILE KEY | list PREFIX | get KEY FILE')

if __name__ == '__main__':
    main(sys.argv[1:])
PY
  cat > $OPT/backup.sh <<'SH'
#!/usr/bin/env bash
# 轻伴: the nightly backup. Dump, encrypt for the owner's key (only the public half is on this server), send to OSS.
set -euo pipefail
pub=$(sed -n 's/^AGE_PUB=//p' /etc/qingban/backup.env)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
runuser -u postgres -- pg_dump -Fc postgres > "$tmp/db.dump"
age -r "$pub" -o "$tmp/db.age" "$tmp/db.dump"
python3 /opt/qingban/oss.py put "$tmp/db.age" "qingban/qingban-$(date +%F-%H%M).dump.age"
SH
  chmod 700 $OPT/backup.sh
}

if [ "${1:-}" = backup ]; then
  export DEBIAN_FRONTEND=noninteractive
  command -v age >/dev/null || { apt-get update -qq; apt-get install -y -qq age >/dev/null; }
  read -rp "Bucket name (Bucket 名称): " BUCKET
  read -rp "Region [cn-hangzhou]: " REGION; REGION=${REGION:-cn-hangzhou}
  read -rp "Backup RAM user AccessKey ID: " AK
  read -rsp "Backup RAM user AccessKey Secret (hidden): " SK; echo
  NEWKEY=
  PUB=$( [ -f $ETC/backup.env ] && sed -n 's/^AGE_PUB=//p' $ETC/backup.env || true)
  if [ -z "$PUB" ]; then
    umask 077; age-keygen -o /root/qingban-backup.key 2>/dev/null
    PUB=$(age-keygen -y /root/qingban-backup.key)
  fi
  # the private key stays here only until it has been shown once (also after a first try that failed)
  [ -f /root/qingban-backup.key ] && NEWKEY=1
  umask 077
  cat > $ETC/backup.env <<EOF
OSS_BUCKET=$BUCKET
OSS_REGION=$REGION
OSS_ENDPOINT=${OSS_ENDPOINT:-oss-$REGION-internal.aliyuncs.com}
OSS_AK=$AK
OSS_SK=$SK
AGE_PUB=$PUB
${OSS_TEST_URL:+OSS_TEST_URL=$OSS_TEST_URL}
EOF
  chmod 600 $ETC/backup.env
  mkdir -p $OPT; backup_files
  echo "30 3 * * * root $OPT/backup.sh >> /var/log/qingban-backup.log 2>&1" > /etc/cron.d/qingban-backup
  say "Sending a first copy now"
  $OPT/backup.sh
  # the old copies kept on this same disk are no longer needed
  find /var/backups/qingban -name '*.dump' -delete 2>/dev/null || true
  if [ -n "$NEWKEY" ]; then
    say "YOUR BACKUP KEY. Save this line now in your password manager. Never send it in a chat."
    echo
    grep '^AGE-SECRET-KEY-' /root/qingban-backup.key
    echo
    echo "Without it nobody, not even you, can open the backups. It is deleted from this server now."
    shred -u /root/qingban-backup.key 2>/dev/null || rm -f /root/qingban-backup.key
  fi
  echo "Done. A copy goes to the bucket every night at 03:30 (log: /var/log/qingban-backup.log)."
  exit 0
fi

if [ "${1:-}" = restore ]; then
  [ -f $ETC/backup.env ] || { echo "Run  bash install.sh backup  first."; exit 1; }
  LAST=$(python3 $OPT/oss.py list qingban/ | awk '/\.dump\.age /{k=$1} END{print k}')
  [ -n "$LAST" ] || { echo "No backups in the bucket yet."; exit 1; }
  echo "Newest backup: $LAST"
  read -rsp "Your backup key (AGE-SECRET-KEY-..., hidden): " KEY; echo
  tmp=$(mktemp -d); chmod 755 "$tmp"; trap 'rm -rf "$tmp"' EXIT
  ( umask 077; printf '%s\n' "$KEY" > "$tmp/key" )
  python3 $OPT/oss.py get "$LAST" "$tmp/db.age"
  age -d -i "$tmp/key" -o "$tmp/db.dump" "$tmp/db.age" || { echo "That key does not open this backup."; exit 1; }
  chmod 644 "$tmp/db.dump"
  if [ "${2:-}" = live ]; then
    read -rp "This replaces ALL live data with $LAST. Type 恢复 to go on: " OK
    [ "$OK" = 恢复 ] || { echo "Stopped, nothing changed."; exit 1; }
    [ -z "$NO_SYSTEMD" ] && systemctl stop qingban-auth qingban-rest qingban-helper
    runuser -u postgres -- pg_restore --clean --if-exists -d postgres "$tmp/db.dump" || true
    [ -z "$NO_SYSTEMD" ] && systemctl start qingban-auth qingban-rest qingban-helper
    DB=postgres
  else
    runuser -u postgres -- dropdb --if-exists qingban_check
    runuser -u postgres -- createdb qingban_check
    runuser -u postgres -- pg_restore -d qingban_check "$tmp/db.dump" 2>/dev/null || true
    DB=qingban_check
  fi
  echo "Restored $LAST into $DB:"
  runuser -u postgres -- psql -d $DB -Atc "select 'accounts: ' || count(*) from auth.users"
  runuser -u postgres -- psql -d $DB -Atc "select '  ' || relname || ': ' || n_live_tup from pg_stat_user_tables where schemaname = 'public' order by relname" 2>/dev/null || true
  [ "${2:-}" = live ] || echo "This was a test into a separate database; the app's data is untouched. Remove it with: sudo -u postgres dropdb qingban_check"
  exit 0
fi

say "1/7 Packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq postgresql caddy python3 curl openssl xz-utils ca-certificates >/dev/null

say "2/7 Secrets (kept in $SECRETS, readable by root only)"
mkdir -p $ETC $OPT/bin $OPT/sql /var/backups/qingban
if [ ! -f $SECRETS ]; then
  umask 077
  cat > $SECRETS <<EOF
JWT_SECRET=$(openssl rand -hex 32)
AUTH_DB_PW=$(openssl rand -hex 24)
REST_DB_PW=$(openssl rand -hex 24)
HOOK_SECRET=$(openssl rand -base64 32)
EOF
  umask 022
fi
chown root:postgres $SECRETS; chmod 640 $SECRETS
set -a; . $SECRETS; set +a
IP=${PUBLIC_IP:-$(public_ip)}
API=http://$IP; [ -f $ETC/site.env ] && API=https://api.$(. $ETC/site.env; echo "$DOMAIN") # after  bash install.sh site

say "3/7 Database"
if [ -n "$NO_SYSTEMD" ]; then pg_ctlcluster "$(ls /etc/postgresql)" main start || true; else systemctl enable --now postgresql; fi
until su postgres -c "psql -qAtc 'select 1'" >/dev/null 2>&1; do sleep 1; done
su postgres -c "psql -v ON_ERROR_STOP=1 -q" <<EOF
do \$\$ begin
  if not exists (select from pg_roles where rolname='anon') then create role anon nologin noinherit; end if;
  if not exists (select from pg_roles where rolname='authenticated') then create role authenticated nologin noinherit; end if;
  if not exists (select from pg_roles where rolname='service_role') then create role service_role nologin noinherit bypassrls; end if;
  if not exists (select from pg_roles where rolname='authenticator') then create role authenticator login noinherit; end if;
  if not exists (select from pg_roles where rolname='supabase_auth_admin') then create role supabase_auth_admin login noinherit createrole; end if;
end \$\$;
alter role authenticator password '$REST_DB_PW';
alter role supabase_auth_admin password '$AUTH_DB_PW';
grant anon, authenticated, service_role to authenticator;
create schema if not exists auth authorization supabase_auth_admin;
grant create on database postgres to supabase_auth_admin;
alter role supabase_auth_admin set search_path = auth;
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
grant usage on schema public, extensions to anon, authenticated, service_role;
grant usage on schema auth to anon, authenticated, service_role;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;
alter role authenticator set statement_timeout = '8s';
EOF

say "4/7 Supabase Auth $AUTH_V and PostgREST $REST_V"
if [ -z "$SKIP_DL" ] && [ ! -x $OPT/bin/auth-$AUTH_V ]; then
  T=$(mktemp -d)
  fetch "https://github.com/supabase/auth/releases/download/$AUTH_V/auth-$AUTH_V-x86.tar.gz" $T/auth.tgz
  tar -xzf $T/auth.tgz -C $T
  install -m 755 "$(find $T -type f -name auth -perm -u+x | head -1)" $OPT/bin/auth-$AUTH_V
  rm -rf $OPT/migrations; cp -r "$(find $T -type d -name migrations | head -1)" $OPT/migrations
  fetch "https://github.com/PostgREST/postgrest/releases/download/$REST_V/postgrest-$REST_V-linux-static-x86-64.tar.xz" $T/rest.txz
  tar -xJf $T/rest.txz -C $T && install -m 755 $T/postgrest $OPT/bin/postgrest-$REST_V
  rm -rf $T
fi
ln -sf $OPT/bin/auth-$AUTH_V $OPT/bin/auth; ln -sf $OPT/bin/postgrest-$REST_V $OPT/bin/postgrest

cat > $ETC/auth.env <<EOF
GOTRUE_API_HOST=127.0.0.1
PORT=9999
API_EXTERNAL_URL=$API/auth/v1
GOTRUE_DB_DRIVER=postgres
GOTRUE_DB_DATABASE_URL=postgres://supabase_auth_admin:$AUTH_DB_PW@127.0.0.1:5432/postgres?sslmode=disable
GOTRUE_DB_MIGRATIONS_PATH=$OPT/migrations
GOTRUE_SITE_URL=app.bluemoon.fasting.cn://auth
GOTRUE_URI_ALLOW_LIST=app.bluemoon.fasting.cn://**
GOTRUE_JWT_SECRET=$JWT_SECRET
GOTRUE_JWT_EXP=3600
GOTRUE_JWT_AUD=authenticated
GOTRUE_JWT_ADMIN_ROLES=service_role
GOTRUE_JWT_DEFAULT_GROUP_NAME=authenticated
GOTRUE_DISABLE_SIGNUP=false
GOTRUE_EXTERNAL_EMAIL_ENABLED=false
GOTRUE_EXTERNAL_PHONE_ENABLED=true
GOTRUE_SMS_AUTOCONFIRM=false
GOTRUE_SMS_OTP_EXP=300
GOTRUE_SMS_OTP_LENGTH=6
GOTRUE_SMS_MAX_FREQUENCY=1s
GOTRUE_RATE_LIMIT_SMS_SENT=36000
GOTRUE_HOOK_SEND_SMS_ENABLED=true
GOTRUE_HOOK_SEND_SMS_URI=http://127.0.0.1:9100/send-sms
GOTRUE_HOOK_SEND_SMS_SECRETS=v1,whsec_$HOOK_SECRET
GOTRUE_EXTERNAL_APPLE_ENABLED=true
GOTRUE_EXTERNAL_APPLE_CLIENT_ID=app.bluemoon.fasting.cn
GOTRUE_EXTERNAL_APPLE_SECRET=unused-id-token-only
GOTRUE_LOG_LEVEL=warn
EOF
[ -f $ETC/review.env ] && cat $ETC/review.env >> $ETC/auth.env  # the reviewer's sign-in (bash install.sh review)
cat > $ETC/rest.env <<EOF
PGRST_DB_URI=postgres://authenticator:$REST_DB_PW@127.0.0.1:5432/postgres
PGRST_DB_SCHEMAS=public
PGRST_DB_ANON_ROLE=anon
PGRST_JWT_SECRET=$JWT_SECRET
PGRST_SERVER_HOST=127.0.0.1
PGRST_SERVER_PORT=3000
PGRST_DB_POOL=10
EOF
chmod 640 $ETC/auth.env $ETC/rest.env; chown root:postgres $ETC/auth.env $ETC/rest.env

say "5/7 Helper (texts, Delete account)"
cat > $OPT/helper.py <<'PY'
# 轻伴 server helper: GoTrue's Send SMS hook -> Alibaba SendSmsVerifyCode, /one-tap (本机号码一键登录), /delete-account.
# Python stdlib only.
import base64, hashlib, hmac, json, os, re, subprocess, threading, time, urllib.error, urllib.parse, urllib.request, uuid
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

def env(path):
    d = {}
    if os.path.exists(path):
        for line in open(path):
            if '=' in line: k, v = line.rstrip('\n').split('=', 1); d[k] = v
    return d

S = env('/etc/qingban/secrets.env')

def b64u(s): return base64.urlsafe_b64decode(s + '=' * (-len(s) % 4))

def jwt_sub(tok):
    try:
        h, p, sig = tok.split('.')
        want = hmac.new(S['JWT_SECRET'].encode(), f'{h}.{p}'.encode(), hashlib.sha256).digest()
        if not hmac.compare_digest(want, b64u(sig)): return None
        c = json.loads(b64u(p))
        return c['sub'] if c.get('exp', 0) > time.time() and c.get('role') == 'authenticated' else None
    except Exception:
        return None

def hook_ok(hdr, body):  # Standard Webhooks signature from Supabase Auth
    try:
        mid, ts, sigs = hdr['webhook-id'], hdr['webhook-timestamp'], hdr['webhook-signature']
        if abs(time.time() - int(ts)) > 300: return False
        key = base64.b64decode(S['HOOK_SECRET'])
        want = base64.b64encode(hmac.new(key, f'{mid}.{ts}.'.encode() + body, hashlib.sha256).digest()).decode()
        return any(hmac.compare_digest(want, s.split(',', 1)[1]) for s in sigs.split() if ',' in s)
    except Exception:
        return False

def ali_rpc(params, method='GET'):
    """One call to Alibaba's 号码认证 API (dypnsapi, RPC signature v1). Returns (answer, error).
    GetMobile takes POST only (Alibaba's API description, 2026-12): sent as GET it answers UnsupportedHTTPMethod, which
    is what every one-tap got on the real server until 0.183.0. The method is part of what is signed."""
    A = env('/etc/qingban/sms.env')
    if not A.get('ALI_AK'): return None, 'Alibaba keys not set up yet (run: bash install.sh sms)'
    p = {'Version': '2017-05-25', 'Format': 'JSON', 'AccessKeyId': A['ALI_AK'],
         'SignatureMethod': 'HMAC-SHA1', 'SignatureVersion': '1.0', 'SignatureNonce': uuid.uuid4().hex,
         'Timestamp': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'), **params}
    q = lambda s: urllib.parse.quote(str(s), safe='~')
    canon = '&'.join(f'{q(k)}={q(p[k])}' for k in sorted(p))
    p['Signature'] = base64.b64encode(hmac.new((A['ALI_SK'] + '&').encode(), f'{method}&%2F&{q(canon)}'.encode(), hashlib.sha1).digest()).decode()
    url = A.get('ALI_ENDPOINT', 'https://dypnsapi.aliyuncs.com/') + '?' + urllib.parse.urlencode(p)
    try:
        req = urllib.request.Request(url, data=b'' if method == 'POST' else None, method=method)
        r = json.loads(urllib.request.urlopen(req, timeout=10).read())
    except urllib.error.HTTPError as e:
        try: r = json.loads(e.read() or b'{}')
        except ValueError: r = {'Code': f'HTTP {e.code}', 'Message': ''}
    except Exception as e:
        return None, f'alibaba unreachable: {e}'
    return (r, None) if r.get('Code') == 'OK' else (None, f"alibaba: {r.get('Code')} {r.get('Message')}")

# Real texts are limited here, not in Supabase Auth (its limits also counted one-tap sign-ins, which send no text:
# 60 sign-ins an hour for the whole app, and no one-tap within a minute of a text): one text a minute for a number,
# and SMS_HOUR_CAP texts an hour for the whole server (sms.env, 300 unless set) so a flood can't run up the bill.
TEXTS, TEXTS_LOCK = {'*': []}, threading.Lock()

def text_slot(ph):
    now = time.time()
    try: cap = int(env('/etc/qingban/sms.env').get('SMS_HOUR_CAP') or 300)
    except ValueError: cap = 300
    with TEXTS_LOCK:
        TEXTS['*'] = [t for t in TEXTS['*'] if now - t < 3600]
        if now - TEXTS.get(ph, 0) < 60: return 'Wait a minute before asking for another code.'
        if len(TEXTS['*']) >= cap: return 'Too many texts this hour. Try again later.'
        if len(TEXTS) > 50000:
            for k in [k for k, t in TEXTS.items() if k != '*' and now - t > 60]: TEXTS.pop(k, None)
        TEXTS['*'].append(now); TEXTS[ph] = now
    return ''

def text_free(ph):  # the text was not sent after all
    with TEXTS_LOCK: TEXTS.pop(ph, None)

def send_sms(phone, code):
    A = env('/etc/qingban/sms.env')
    _, err = ali_rpc({'Action': 'SendSmsVerifyCode', 'PhoneNumber': phone[-11:], 'CountryCode': '86',
                      'SignName': A.get('SMS_SIGN', ''), 'TemplateCode': A.get('SMS_TEMPLATE', ''),
                      'TemplateParam': json.dumps({'code': code, 'min': '5'})})
    return err

# 本机号码一键登录 (Tengbo picked A, 2026-12-07): the app gets a one-time token from the phone's carrier through
# Alibaba's SDK; Alibaba turns it into the phone's number (GetMobile). The number then signs in through Supabase
# Auth's own phone code, except that this helper catches the code in the Send SMS hook instead of texting it, so
# accounts, sessions and refresh work exactly as with a texted code.
CAUGHT, CAUGHT_LOCK = {}, threading.Lock()

def auth(path, body):
    req = urllib.request.Request('http://127.0.0.1:9999' + path, data=json.dumps(body).encode(), method='POST',
                                 headers={'Content-Type': 'application/json'})
    try:
        return 200, json.loads(urllib.request.urlopen(req, timeout=15).read() or b'{}')
    except urllib.error.HTTPError as e:
        try: return e.code, json.loads(e.read() or b'{}')
        except Exception: return e.code, {}
    except Exception as e:
        return 502, {'msg': f'auth unreachable: {e}'}

def plain(x):  # for the notes and the app's test line: short, and never a phone number or a token
    return re.sub(r'[0-9A-Za-z+/=_-]{24,}|\d{7,}', '…', str(x))[:160]

def one_tap(token):
    """Every try leaves one line in the helper's log (bash install.sh onetap shows them): 'one-tap ok', or
    'one-tap fail <step> <why>' with step = number (Alibaba), otp, hook or verify (Supabase Auth). No numbers."""
    def fail(code, step, why):
        print('one-tap fail', step, code, plain(why), flush=True)
        return code, {'error': 'one-tap', 'step': step, 'message': plain(why)}
    r, err = ali_rpc({'Action': 'GetMobile', 'AccessToken': token}, 'POST')
    if err: return fail(400, 'number', err)
    mobile = ((r.get('GetMobileResultDTO') or {}).get('Mobile') or '').strip()
    if not (len(mobile) == 11 and mobile.isdigit()): return fail(400, 'number', 'alibaba gave no number')
    key = '86' + mobile
    with CAUGHT_LOCK: CAUGHT[key] = None
    try:
        ask = {'phone': '+' + key, 'create_user': True, 'channel': 'sms'}
        code, ans = auth('/otp', ask)
        if code == 429:  # Supabase Auth's own pause between two codes for a number: once more, a moment later
            time.sleep(1.2); code, ans = auth('/otp', ask)
        if code != 200: return fail(code, 'otp', ans.get('msg') or ans.get('message') or ans.get('error_code') or 'refused')
        with CAUGHT_LOCK: otp = CAUGHT.get(key)
        if not otp: return fail(500, 'hook', 'the code never reached the helper')
        code, ans = auth('/verify', {'type': 'sms', 'phone': '+' + key, 'token': otp})
        if code != 200: return fail(code, 'verify', ans.get('msg') or ans.get('message') or ans.get('error_code') or 'refused')
        print('one-tap ok', flush=True)
        return code, ans
    finally:
        with CAUGHT_LOCK: CAUGHT.pop(key, None)

def psql(sql, uid):
    return subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-qAt', '-v', f'uid={uid}', '-c', sql], capture_output=True, text=True).returncode == 0

# 轻伴's anonymous usage numbers (the app's state/stats.dart): a fixed list of event names, a random id made on the
# phone, a plan id and one short word. Anything else is dropped. Kept in schema stats, which the app's API can't read.
EVENTS = {'app_open', 'setup_done', 'fast_start_first', 'fast_start_second', 'fast_end_first', 'fast_end', 'group_make',
          'group_join', 'invite_send', 'cheer_send', 'care_on', 'cheat_day', 'sign_in', 'live_on'}
INSTALL = re.compile(r'^[0-9a-f]{32}$')
WORD = re.compile(r'^[a-z0-9_:-]{1,16}$')
APPV = re.compile(r'^[0-9A-Za-z.+-]{1,24}$')
SEEN, SEEN_LOCK, SEEN_DAY = {}, threading.Lock(), ['']  # (install, kind) -> count today; '*' = everyone

def allow(install, kind, most):  # most = (per phone a day, this many now, everyone a day)
    day = time.strftime('%Y-%m-%d')
    with SEEN_LOCK:
        if SEEN_DAY[0] != day or len(SEEN) > 200000: SEEN.clear(); SEEN_DAY[0] = day
        n, total = SEEN.get((install, kind), 0) + most[1], SEEN.get(('*', kind), 0) + most[1]
        if n > most[0] or total > most[2]: return False
        SEEN[(install, kind)] = n; SEEN[('*', kind)] = total
        return True

def put(sql, **v):  # values go in as psql variables (:'name' quotes them), never pasted into the SQL
    args = ['psql', '-v', 'ON_ERROR_STOP=1', '-qAt']
    for k, x in v.items(): args += ['-v', f'{k}={x}']
    return subprocess.run(args, input=sql, capture_output=True, text=True).returncode == 0

def events(d):
    inst = d.get('install') if isinstance(d, dict) else None
    evs = d.get('events') if isinstance(d, dict) else None
    if not isinstance(inst, str) or not INSTALL.match(inst) or not isinstance(evs, list) or not 0 < len(evs) <= 50:
        return 400, {'error': 'events'}
    app = d['app'] if isinstance(d.get('app'), str) and APPV.match(d['app']) else ''
    now, rows = int(time.time() * 1000), []
    for x in evs:
        if not isinstance(x, dict) or x.get('e') not in EVENTS: continue
        at = x['at'] if isinstance(x.get('at'), int) and now - 31 * 86400000 < x['at'] < now + 86400000 else now
        w = lambda k: x[k] if isinstance(x.get(k), str) and WORD.match(x[k]) else None
        rows.append({'e': x['e'], 'at': at, 'plan': w('plan'), 'd': w('d')})
    if not rows: return 200, {'ok': 0}
    if not allow(inst, 'e', (1000, len(rows), 500000)): return 429, {'error': 'too many'}
    ok = put("insert into stats.events (at, install, app, event, plan, detail) "
             "select to_timestamp((x->>'at')::bigint / 1000.0), :'inst', :'app', x->>'e', x->>'plan', x->>'d' "
             "from json_array_elements(:'j'::json) x;", inst=inst, app=app, j=json.dumps(rows))
    return (200, {'ok': len(rows)}) if ok else (500, {'error': 'events'})

def crash(d):
    inst = d.get('install') if isinstance(d, dict) else None
    if not isinstance(inst, str) or not INSTALL.match(inst): return 400, {'error': 'crash'}
    if not allow(inst, 'c', (5, 1, 5000)): return 429, {'error': 'too many'}
    app = d['app'] if isinstance(d.get('app'), str) and APPV.match(d['app']) else ''
    txt = lambda k, n: (d.get(k) if isinstance(d.get(k), str) else '')[:n].replace('\x00', '')
    ok = put("insert into stats.crashes (install, app, message, stack) values (:'inst', :'app', :'msg', :'stack');",
             inst=inst, app=app, msg=txt('message', 1000), stack=txt('stack', 6000))
    return (200, {'ok': True}) if ok else (500, {'error': 'crash'})

# 轻伴's Send feedback (0.182.0): the same shape and checks as Bluemoon's supabase/functions/feedback, kept in schema
# stats (not in the app's API), never sent abroad. No account, no phone number: nothing that names the person.
KINDS = {'bug', 'idea', 'other'}
# 0.192.0: "可以联系我" adds an email or a WeChat ID (微信号) when the person turns it on; anything else is dropped.
# The email rule is the same as Bluemoon's (supabase/functions/feedback/slack.ts, mobile/lib/core/feedback.dart).
REPLY = re.compile(r"^(?:[A-Za-z0-9._%+'-]{1,64}@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}|[A-Za-z][-_A-Za-z0-9]{5,19})$")

def feedback(d):
    if not isinstance(d, dict) or d.get('kind') not in KINDS: return 400, {'error': 'feedback'}
    txt = lambda k, n: (d.get(k) if isinstance(d.get(k), str) else '').replace('\x00', '').strip()[:n]
    text = txt('text', 1000)
    if len(text) < 3: return 400, {'error': 'feedback'}
    if not allow('*', 'f', (300, 1, 2000)): return 429, {'error': 'too many'}
    app = d['app'] if isinstance(d.get('app'), str) and APPV.match(d['app']) else ''
    to = txt('reply', 80)
    ok = put("insert into stats.feedback (kind, text, app, device, lang, reply) "
             "values (:'kind', :'text', :'app', :'dev', :'lang', nullif(:'to', ''));",
             kind=d['kind'], text=text, app=app, dev=txt('device', 60), lang='en' if d.get('lang') == 'en' else 'zh',
             to=to if len(to) <= 80 and REPLY.match(to) else '')
    if ok: threading.Thread(target=feishu_send, args=(feishu_card(d['kind'], text, app, txt('device', 60),
                            'en' if d.get('lang') == 'en' else 'zh', to if len(to) <= 80 and REPLY.match(to) else ''),),
                            daemon=True).start()
    return (200, {'ok': True}) if ok else (500, {'error': 'feedback'})

# 0.192.1: each new message also goes, as a card, to the team's 飞书 (Feishu) group the moment it arrives (Tengbo,
# 2026-12-10: "auto update with these feedback … better to be free"). 飞书 is run from mainland China (feishu.cn, not
# Lark), so the words stay in China. A group's custom bot (自定义机器人) with 签名校验; `bash install.sh feishu` keeps
# its address and secret in /etc/qingban/feishu.env (read on every send, so no restart). In the background: a slow or
# refused 飞书 never holds up the app, and the message is already saved.
FEISHU_KIND = {'bug': ('问题', 'red'), 'idea': ('想法', 'green'), 'other': ('其他', 'blue')}

def feishu_card(kind, text, app, dev, lang, to):
    t, color = FEISHU_KIND.get(kind, ('其他', 'blue'))
    rows = [('类型', t), ('App', '轻伴 · iPhone'), ('版本', app or '—'), ('设备', dev or '—'),
            ('语言', 'English' if lang == 'en' else '中文'), ('联系方式', to or '没有留')]
    return {'config': {'wide_screen_mode': True},
            'header': {'template': color, 'title': {'tag': 'plain_text', 'content': f'轻伴 · {t}'}},
            'elements': [{'tag': 'div', 'fields': [{'is_short': True, 'text': {'tag': 'plain_text', 'content': f'{k}：{v}'}}
                                                    for k, v in rows]},
                         {'tag': 'hr'},
                         {'tag': 'div', 'text': {'tag': 'plain_text', 'content': text}}]}

def feishu_sign(secret, ts):  # 飞书's 签名校验: HMAC-SHA256 keyed with "timestamp\nsecret" over nothing, base64
    return base64.b64encode(hmac.new(f'{ts}\n{secret}'.encode(), b'', hashlib.sha256).digest()).decode()

def feishu_send(card, path='/etc/qingban/feishu.env'):
    F = env(path)
    if not F.get('HOOK'): return 'off'
    body = {'msg_type': 'interactive', 'card': card}
    if F.get('SECRET'):
        ts = str(int(time.time()))
        body.update(timestamp=ts, sign=feishu_sign(F['SECRET'], ts))
    try:
        req = urllib.request.Request(F['HOOK'], json.dumps(body, ensure_ascii=False).encode(), {'Content-Type': 'application/json'})
        with urllib.request.urlopen(req, timeout=10) as r: res = json.loads(r.read() or b'{}')
        code = res.get('code', res.get('StatusCode', 0))
        out = 'ok' if code == 0 else f"refused {code} {str(res.get('msg', res.get('StatusMessage', '')))[:120]}"
    except Exception as e:
        out = f'error {str(e)[:120]}'
    print('feishu', out, flush=True)
    return out

# 轻伴's Cheer notifications (0.181.0), the same rules as Bluemoon's supabase/functions/cheer-push: wait until the
# app's Undo has passed, then only if the cheer is still there, once per sender, friend and day (cheer_pushes), only to
# the friend's iPhones that allow it (push_tokens), naming the sender and the group, never hours or weight. Sent to
# Apple's push service (HTTP/2, curl) with a token signed by the team's push key (ES256, openssl).
UNDO_S, FRESH_S = 6.5, 600
APNS_JWT = {'tok': '', 'at': 0}

def ask(sql, **v):  # one value back (a number, or a JSON text); '' when nothing
    args = ['psql', '-v', 'ON_ERROR_STOP=1', '-qAt']
    for k, x in v.items(): args += ['-v', f'{k}={x}']
    r = subprocess.run(args, input=sql, capture_output=True, text=True)
    if r.returncode: raise RuntimeError(r.stderr.strip()[:300])
    return r.stdout.strip()

def b64e(b): return base64.urlsafe_b64encode(b).rstrip(b'=').decode()

def der_to_raw(der):  # ECDSA signature: ASN.1 SEQUENCE { INTEGER r, INTEGER s } -> r || s, 32 bytes each
    i = 2 if der[1] < 0x80 else 3
    out = b''
    for _ in range(2):
        n = der[i + 1]; v = der[i + 2:i + 2 + n]; i += 2 + n
        out += v.lstrip(b'\x00').rjust(32, b'\x00')
    return out

def apns_jwt(A):  # Apple takes a token up to an hour old and refuses one made more often than every 20 minutes
    if APNS_JWT['tok'] and time.time() - APNS_JWT['at'] < 40 * 60: return APNS_JWT['tok']
    now = int(time.time())
    hp = b64e(json.dumps({'alg': 'ES256', 'kid': A['APNS_KEY_ID']}, separators=(',', ':')).encode()) + '.' + \
         b64e(json.dumps({'iss': A['APNS_TEAM_ID'], 'iat': now}, separators=(',', ':')).encode())
    der = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', '/etc/qingban/apns.p8'], input=hp.encode(), capture_output=True, check=True).stdout
    APNS_JWT.update(tok=hp + '.' + b64e(der_to_raw(der)), at=now)
    return APNS_JWT['tok']

def apns_send(A, host, token, payload, collapse):
    r = subprocess.run(['curl', '-s', '--http2', '--max-time', '15', '-o', '-', '-w', '\n%{http_code}',
                        '-H', f'authorization: bearer {apns_jwt(A)}', '-H', f"apns-topic: {A['APNS_TOPIC']}",
                        '-H', 'apns-push-type: alert', '-H', 'apns-priority: 10', '-H', f'apns-collapse-id: {collapse}',
                        '--data-binary', '@-', f'{host}/3/device/{token}'], input=json.dumps(payload).encode(), capture_output=True)
    body, _, code = r.stdout.decode(errors='replace').rpartition('\n')
    return int(code or 0), body

def siwa_secret(W):  # Apple's client secret for Sign in with Apple: ES256, signed with the key from `install.sh siwa`
    now = int(time.time())
    hp = b64e(json.dumps({'alg': 'ES256', 'kid': W['SIWA_KEY_ID']}, separators=(',', ':')).encode()) + '.' + \
         b64e(json.dumps({'iss': W['SIWA_TEAM_ID'], 'iat': now, 'exp': now + 300, 'aud': 'https://appleid.apple.com',
                          'sub': W['SIWA_CLIENT_ID']}, separators=(',', ':')).encode())
    der = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', '/etc/qingban/siwa.p8'], input=hp.encode(), capture_output=True, check=True).stdout
    return hp + '.' + b64e(der_to_raw(der))

def siwa_revoke(W, code):  # the authorization code -> Apple's refresh token -> revoked; '' when done, else why not
    sec = siwa_secret(W)
    def post(path, d):
        req = urllib.request.Request('https://appleid.apple.com' + path, data=urllib.parse.urlencode(d).encode(),
                                     headers={'Content-Type': 'application/x-www-form-urlencoded'})
        try:
            with urllib.request.urlopen(req, timeout=15) as r: return r.status, json.loads(r.read() or b'{}')
        except urllib.error.HTTPError as e: return e.code, {}
    c, t = post('/auth/token', {'client_id': W['SIWA_CLIENT_ID'], 'client_secret': sec, 'code': code, 'grant_type': 'authorization_code'})
    tok = t.get('refresh_token') or t.get('access_token')
    if c != 200 or not tok: return f'token {c} {t.get("error", "")}'
    c, _ = post('/auth/revoke', {'client_id': W['SIWA_CLIENT_ID'], 'client_secret': sec, 'token': tok,
                                 'token_type_hint': 'refresh_token' if t.get('refresh_token') else 'access_token'})
    return '' if c == 200 else f'revoke {c}'

def words(lang, name, group, copy, roll):
    own = [c for c in copy if c.get('lang') == ('zh' if lang == 'zh' else 'en') and (c.get('title') or '').strip()]
    t = own[min(len(own) - 1, int(roll * len(own)))] if own else \
        ({'title': '{name} 正在为你加油！✨', 'body': '{group}'} if lang == 'zh' else {'title': '{name} is cheering for you now! ✨', 'body': '{group}'})
    fill = lambda x: re.sub(r'\{(name|group)\}', lambda m: name if m.group(1) == 'name' else group, x or '')
    return fill(t['title']), fill(t.get('body', ''))

def cheer_push(frm, gid, to, day):
    import random
    time.sleep(UNDO_S)
    v = dict(f=frm, g=gid, t=to, d=day)
    age = ask("select extract(epoch from now() - created_at)::int from public.cheers where group_id = :'g'::uuid and "
              "from_user = :'f'::uuid and to_user = :'t'::uuid and day = :'d'::date;", **v)
    if not age: return 'withdrawn'
    if int(age) > FRESH_S: return 'old'
    if ask("select count(*) from public.group_members where group_id = :'g'::uuid and user_id in (:'f'::uuid, :'t'::uuid);", **v) != '2':
        return 'not_members'
    phones = json.loads(ask("select coalesce(json_agg(json_build_object('token', token, 'lang', lang)), '[]') from public.push_tokens "
                            "where user_id = :'t'::uuid and cheers and platform = 'ios';", **v) or '[]')
    if not phones: return 'no_phones'
    A = env('/etc/qingban/apns.env')
    if not A.get('APNS_KEY_ID') or not os.path.exists('/etc/qingban/apns.p8'): return 'no_key (bash install.sh push)'
    if not ask("insert into public.cheer_pushes (group_id, from_user, to_user, day) values (:'g'::uuid, :'f'::uuid, :'t'::uuid, :'d'::date) "
               "on conflict do nothing returning 1;", **v):
        return 'already_sent'
    who = json.loads(ask("select json_build_object('name', (select display_name from public.profiles where user_id = :'f'::uuid), "
                         "'group', (select name from public.groups where id = :'g'::uuid));", **v))
    name, gname = who.get('name') or '', who.get('group') or ''
    if not name: return 'no_name'
    try:
        copy = json.loads(ask("select coalesce(json_agg(json_build_object('lang', lang, 'title', title, 'body', body) order by key), '[]') "
                              "from public.notification_copy where key ~ '^cheer(_[a-z])?$' and active;") or '[]')
    except Exception:
        copy = []  # the table isn't there: the built-in words
    roll, sent = random.random(), 0
    host = A.get('APNS_HOST', 'https://api.push.apple.com')
    for ph in phones:
        title, body = words(ph['lang'], name, gname, copy, roll)
        payload = {'aps': {'alert': {'title': title, 'body': body}, 'sound': 'bm_cheer2.wav', 'thread-id': gid}, 'kind': 'cheer', 'gid': gid}
        collapse = f'cheer-{gid}-{frm}'[:64]
        code, err = apns_send(A, host, ph['token'], payload, collapse)
        if code == 400 and 'BadDeviceToken' in err and 'sandbox' not in host:  # a build from Xcode: Apple's test service
            code, err = apns_send(A, A.get('APNS_SANDBOX', 'https://api.sandbox.push.apple.com'), ph['token'], payload, collapse)
        if code == 200: sent += 1; continue
        if code == 410 or 'BadDeviceToken' in err or 'Unregistered' in err:  # the app was removed: forget that phone
            ask("delete from public.push_tokens where token = :'k';", k=ph['token'])
        else:
            print('apns', code, err[:300], flush=True)
            if code == 403: APNS_JWT['tok'] = ''  # a refused token: make a new one next time
    if not sent:  # nothing reached a phone: forget the mark, so a cheer later today can try again
        ask("delete from public.cheer_pushes where group_id = :'g'::uuid and from_user = :'f'::uuid and to_user = :'t'::uuid and day = :'d'::date;", **v)
    return f'sent {sent}/{len(phones)}'

def cheer_job(*a):
    try: print('cheer-push', cheer_push(*a), flush=True)
    except Exception as e: print('cheer-push error', e, flush=True)

class H(BaseHTTPRequestHandler):
    def reply(self, code, obj):
        b = json.dumps(obj).encode()
        self.send_response(code); self.send_header('Content-Type', 'application/json'); self.send_header('Content-Length', str(len(b)))
        self.end_headers(); self.wfile.write(b)
    def log_message(self, *a): pass
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0))
        if self.path == '/send-sms':
            if not hook_ok({k.lower(): v for k, v in self.headers.items()}, body): return self.reply(401, {'error': {'http_code': 401, 'message': 'bad signature'}})
            d = json.loads(body)
            ph = ''.join(c for c in d['user']['phone'] if c.isdigit())
            with CAUGHT_LOCK:
                if ph in CAUGHT: CAUGHT[ph] = d['sms']['otp']; return self.reply(200, {})  # one-tap: no text
            wait = text_slot(ph)
            if wait: return self.reply(400, {'error': {'http_code': 429, 'message': wait}})
            err = send_sms(d['user']['phone'], d['sms']['otp'])
            if err: text_free(ph); print(err, flush=True); return self.reply(500, {'error': {'http_code': 500, 'message': err}})
            return self.reply(200, {})
        if self.path == '/one-tap':
            try: tok = json.loads(body or b'{}').get('token') or ''
            except Exception: tok = ''
            if not tok or len(tok) > 4096: return self.reply(400, {'error': 'one-tap', 'message': 'no token'})
            return self.reply(*one_tap(tok))
        if self.path == '/delete-account':
            uid = jwt_sub((self.headers.get('Authorization') or '').replace('Bearer ', '').strip())
            if not uid: return self.reply(401, {'error': 'signed out'})
            uuid.UUID(uid)
            # an Apple account on an iPhone: Apple's code first, then revoke (siwa_revoke; the account goes either way)
            try: b = json.loads(body or b'{}')
            except Exception: b = {}
            W = env('/etc/qingban/siwa.env') if os.path.exists('/etc/qingban/siwa.env') else {}
            if isinstance(b, dict) and b.get('ios') is True and W.get('SIWA_KEY_ID') and os.path.exists('/etc/qingban/siwa.p8') and \
               ask("select count(*) from auth.identities where user_id = :'u' and provider = 'apple'", u=uid) not in ('', '0'):
                code = b.get('apple_code')
                if not isinstance(code, str) or not code or len(code) > 2048: return self.reply(200, {'apple': True})
                try: why = siwa_revoke(W, code)
                except Exception as e: why = f'error {e}'
                if why: print('apple revoke failed:', why, flush=True)
            ok = subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-qAt', '-c',
                                 f"delete from public.lightly_state where user_id = '{uid}'; delete from auth.users where id = '{uid}';"],
                                capture_output=True, text=True).returncode == 0
            return self.reply(200, {'ok': True}) if ok else self.reply(500, {'error': 'account'})
        if self.path == '/feedback':
            if len(body) > 8192: return self.reply(413, {'error': 'too big'})
            try: d = json.loads(body or b'{}')
            except Exception: return self.reply(400, {'error': 'json'})
            return self.reply(*feedback(d))
        if self.path in ('/events', '/crash'):
            if len(body) > 65536: return self.reply(413, {'error': 'too big'})
            try: d = json.loads(body or b'{}')
            except Exception: return self.reply(400, {'error': 'json'})
            return self.reply(*(events(d) if self.path == '/events' else crash(d)))
        if self.path == '/cheer-push':  # 轻伴's Cheer notifications through Apple's push service (cheer_push above)
            frm = jwt_sub((self.headers.get('Authorization') or '').replace('Bearer ', '').strip())
            if not frm: return self.reply(401, {'error': 'signed out'})
            try: b = json.loads(body or b'{}')
            except Exception: return self.reply(400, {'error': 'body'})
            gid, to, day = (str(b.get(k) or '') for k in ('gid', 'to', 'day'))
            try: uuid.UUID(gid); uuid.UUID(to); uuid.UUID(frm)
            except Exception: return self.reply(400, {'error': 'bad'})
            if not re.match(r'^\d{4}-\d{2}-\d{2}$', day) or to == frm: return self.reply(400, {'error': 'bad'})
            # answer at once; the notification waits for the Undo window in the background
            threading.Thread(target=cheer_job, args=(frm, gid, to, day), daemon=True).start()
            return self.reply(202, {'ok': True})
        self.reply(404, {'error': 'not found'})

if __name__ == '__main__':
    ThreadingHTTPServer(('127.0.0.1', 9100), H).serve_forever()
PY

if [ -z "$NO_SYSTEMD" ]; then
  unit() { cat > /etc/systemd/system/qingban-$1.service <<EOF
[Unit]
Description=轻伴 $1
After=postgresql.service
[Service]
User=postgres
EnvironmentFile=-$ETC/$1.env
ExecStart=$2
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
EOF
  }
  unit auth $OPT/bin/auth
  unit rest $OPT/bin/postgrest
  unit helper "/usr/bin/python3 $OPT/helper.py"
  systemctl daemon-reload
  systemctl enable --now qingban-auth qingban-rest qingban-helper
  systemctl restart qingban-auth qingban-rest qingban-helper
else
  (set -a; . $ETC/auth.env; su postgres -s /bin/bash -c "$OPT/bin/auth >/tmp/auth.log 2>&1 &")
  (set -a; . $ETC/rest.env; su postgres -s /bin/bash -c "$OPT/bin/postgrest >/tmp/rest.log 2>&1 &")
  su postgres -s /bin/bash -c "python3 $OPT/helper.py >/tmp/helper.log 2>&1 &"
fi
for i in $(seq 60); do curl -fs http://127.0.0.1:9999/health >/dev/null && break; sleep 1; done
curl -fs http://127.0.0.1:9999/health >/dev/null || { echo "Supabase Auth did not start"; journalctl -u qingban-auth -n 30 --no-pager 2>/dev/null || cat /tmp/auth.log; exit 1; }

say "6/7 The app's tables (from the Bluemoon repo, branch $BRANCH)"
if [ -z "${SQL_DIR:-}" ]; then
  SQL_DIR=$(mktemp -d) # just the five files, not the whole repo
  for f in schema friends push notification_copy trend; do
    fetch "https://raw.githubusercontent.com/KingTBO/Bluemoon/$BRANCH/supabase/$f.sql" $SQL_DIR/$f.sql
  done
fi
cp "$SQL_DIR"/*.sql $OPT/sql/; chmod 644 $OPT/sql/*.sql
for f in schema friends push notification_copy trend; do
  su postgres -c "psql -v ON_ERROR_STOP=1 -q -f $OPT/sql/$f.sql" >/dev/null && echo "  $f.sql ok"
done
su postgres -c "psql -qc \"notify pgrst, 'reload schema'\""
# 轻伴's anonymous usage numbers: only the helper (as postgres) writes and  bash install.sh stats  reads; not in the API
su postgres -c "psql -v ON_ERROR_STOP=1 -q" <<'SQL' && echo "  stats ok"
create schema if not exists stats;
revoke all on schema stats from public;
create table if not exists stats.events (
  id bigserial primary key, at timestamptz not null, got timestamptz not null default now(),
  install text not null, app text, event text not null, plan text, detail text);
create index if not exists events_at on stats.events (at);
create index if not exists events_install on stats.events (install, event);
create table if not exists stats.crashes (
  id bigserial primary key, at timestamptz not null default now(), install text not null, app text, message text, stack text);
create index if not exists crashes_at on stats.crashes (at);
create table if not exists stats.feedback (
  id bigserial primary key, at timestamptz not null default now(), kind text not null, text text not null,
  app text, device text, lang text, done boolean not null default false);
create index if not exists feedback_at on stats.feedback (at);
alter table stats.feedback add column if not exists reply text;
SQL

write_caddyfile
[ ! -f $ETC/site.env ] || ( site_files ) || echo "  (the website keeps its old pages)" # a re-run also brings the newest pages
if [ -z "$NO_SYSTEMD" ]; then systemctl enable caddy >/dev/null 2>&1; systemctl restart caddy; else caddy start --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1; fi

# a copy of the data every night at 03:30: to the OSS bucket once  bash install.sh backup  has run, else on this disk
if [ -f $ETC/backup.env ]; then
  backup_files
else
  cat > /etc/cron.d/qingban-backup <<'EOF'
30 3 * * * postgres pg_dump -Fc postgres > /var/backups/qingban/qingban-$(date +\%F).dump && find /var/backups/qingban -name '*.dump' -mtime +14 -delete
EOF
  chown postgres /var/backups/qingban
fi

# usage numbers are kept 13 months, crash reports 90 days, feedback 2 years
cat > /etc/cron.d/qingban-stats <<'EOF'
10 4 * * * postgres psql -qc "delete from stats.events where at < now() - interval '400 days'; delete from stats.crashes where at < now() - interval '90 days'; delete from stats.feedback where at < now() - interval '730 days';" >/dev/null
EOF

say "7/7 Done"
key() { python3 - "$1" <<'PY'
import base64, hashlib, hmac, json, os, sys, time
e = lambda b: base64.urlsafe_b64encode(b).rstrip(b'=').decode()
h = e(json.dumps({'alg': 'HS256', 'typ': 'JWT'}, separators=(',', ':')).encode())
now = int(time.time())
p = e(json.dumps({'role': sys.argv[1], 'iss': 'supabase', 'iat': now, 'exp': now + 10 * 365 * 86400}, separators=(',', ':')).encode())
s = e(hmac.new(os.environ['JWT_SECRET'].encode(), f'{h}.{p}'.encode(), hashlib.sha256).digest())
print(f'{h}.{p}.{s}')
PY
}
[ -f $ETC/anon.key ] || key anon > $ETC/anon.key
[ -f $ETC/service.key ] || (umask 077; key service_role > $ETC/service.key)
code=$(curl -s -o /dev/null -w '%{http_code}' -H "apikey: $(cat $ETC/anon.key)" http://127.0.0.1/auth/v1/settings)
echo "Check: /auth/v1/settings answered $code (200 is right)"
echo
echo "Put these two into GitHub (Settings > Secrets and variables > Actions > Variables):"
echo "  CN_CLOUD_URL = $API"
echo "  CN_CLOUD_KEY = $(cat $ETC/anon.key)"
echo
echo "Both are public, like the app's own. Texts: run  bash install.sh sms"
