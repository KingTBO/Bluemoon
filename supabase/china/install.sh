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

fetch() { # url file: GitHub can be slow or blocked from mainland China, so try two mirrors after it
  # Mirrors first (github.com often crawls from China); a download slower than 20 KB/s for 30 s is dropped.
  for pre in "https://ghfast.top/" "https://gh-proxy.com/" ""; do
    if curl -fL --retry 1 --connect-timeout 15 --speed-limit 20000 --speed-time 30 --max-time 600 -o "$2" "$pre$1"; then return 0; fi
    echo "  (could not download from ${pre:-github.com}, trying another way)"
  done
  echo "Download failed: $1"; exit 1
}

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
IP=${PUBLIC_IP:-$(curl -fs --max-time 5 http://100.100.100.200/latest/meta-data/eipv4 || curl -fs --max-time 5 http://100.100.100.200/latest/meta-data/public-ipv4 || curl -fs --max-time 10 https://ifconfig.me || echo 127.0.0.1)}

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
API_EXTERNAL_URL=http://$IP/auth/v1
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
GOTRUE_SMS_MAX_FREQUENCY=60s
GOTRUE_RATE_LIMIT_SMS_SENT=60
GOTRUE_HOOK_SEND_SMS_ENABLED=true
GOTRUE_HOOK_SEND_SMS_URI=http://127.0.0.1:9100/send-sms
GOTRUE_HOOK_SEND_SMS_SECRETS=v1,whsec_$HOOK_SECRET
GOTRUE_EXTERNAL_APPLE_ENABLED=true
GOTRUE_EXTERNAL_APPLE_CLIENT_ID=app.bluemoon.fasting.cn
GOTRUE_EXTERNAL_APPLE_SECRET=unused-id-token-only
GOTRUE_LOG_LEVEL=warn
EOF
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
# 轻伴 server helper: GoTrue's Send SMS hook -> Alibaba SendSmsVerifyCode, and /delete-account. Python stdlib only.
import base64, hashlib, hmac, json, os, subprocess, time, urllib.parse, urllib.request, uuid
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

def send_sms(phone, code):
    A = env('/etc/qingban/sms.env')
    if not A.get('ALI_AK'): return 'texts not set up yet (run: bash install.sh sms)'
    p = {'Action': 'SendSmsVerifyCode', 'Version': '2017-05-25', 'Format': 'JSON', 'AccessKeyId': A['ALI_AK'],
         'SignatureMethod': 'HMAC-SHA1', 'SignatureVersion': '1.0', 'SignatureNonce': uuid.uuid4().hex,
         'Timestamp': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
         'PhoneNumber': phone[-11:], 'CountryCode': '86', 'SignName': A['SMS_SIGN'], 'TemplateCode': A['SMS_TEMPLATE'],
         'TemplateParam': json.dumps({'code': code, 'min': '5'})}
    q = lambda s: urllib.parse.quote(str(s), safe='~')
    canon = '&'.join(f'{q(k)}={q(p[k])}' for k in sorted(p))
    p['Signature'] = base64.b64encode(hmac.new((A['ALI_SK'] + '&').encode(), f'GET&%2F&{q(canon)}'.encode(), hashlib.sha1).digest()).decode()
    url = A.get('ALI_ENDPOINT', 'https://dypnsapi.aliyuncs.com/') + '?' + urllib.parse.urlencode(p)
    try:
        r = json.loads(urllib.request.urlopen(url, timeout=10).read())
    except urllib.error.HTTPError as e:
        r = json.loads(e.read() or b'{}')
    except Exception as e:
        return f'alibaba unreachable: {e}'
    return None if r.get('Code') == 'OK' else f"alibaba: {r.get('Code')} {r.get('Message')}"

def psql(sql, uid):
    return subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-qAt', '-v', f'uid={uid}', '-c', sql], capture_output=True, text=True).returncode == 0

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
            err = send_sms(d['user']['phone'], d['sms']['otp'])
            if err: print(err, flush=True); return self.reply(500, {'error': {'http_code': 500, 'message': err}})
            return self.reply(200, {})
        if self.path == '/delete-account':
            uid = jwt_sub((self.headers.get('Authorization') or '').replace('Bearer ', '').strip())
            if not uid: return self.reply(401, {'error': 'signed out'})
            uuid.UUID(uid)
            ok = subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-qAt', '-c',
                                 f"delete from public.lightly_state where user_id = '{uid}'; delete from auth.users where id = '{uid}';"],
                                capture_output=True, text=True).returncode == 0
            return self.reply(200, {'ok': True}) if ok else self.reply(500, {'error': 'account'})
        if self.path == '/cheer-push':  # no push in the China edition yet
            return self.reply(200, {'sent': 0})
        self.reply(404, {'error': 'not found'})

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

cat > /etc/caddy/Caddyfile <<EOF
:80 {
	handle_path /auth/v1/* {
		reverse_proxy 127.0.0.1:9999
	}
	handle_path /rest/v1/* {
		reverse_proxy 127.0.0.1:3000
	}
	handle_path /functions/v1/* {
		reverse_proxy 127.0.0.1:9100
	}
	respond / "轻伴" 200
}
EOF
if [ -z "$NO_SYSTEMD" ]; then systemctl enable caddy >/dev/null 2>&1; systemctl restart caddy; else caddy start --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1; fi

# a copy of the data every night at 03:30, the last 14 kept
cat > /etc/cron.d/qingban-backup <<'EOF'
30 3 * * * postgres pg_dump -Fc postgres > /var/backups/qingban/qingban-$(date +\%F).dump && find /var/backups/qingban -name '*.dump' -mtime +14 -delete
EOF
chown postgres /var/backups/qingban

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
echo "  CN_CLOUD_URL = http://$IP"
echo "  CN_CLOUD_KEY = $(cat $ETC/anon.key)"
echo
echo "Both are public, like the app's own. Texts: run  bash install.sh sms"
