#!/usr/bin/env bash
# Isolated staging only. PostgreSQL TLS disabled. Restore verify-full before production.
# AL-SADEEM | isolated staging release for Debian/Ubuntu. Run as deployment user.
set -Eeuo pipefail
set +x
umask 027
export PATH="/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
REV=a1b2dd1663a63679c26aa5a777acd6b31e0164a6
BASE=/var/www/pay.al-sadeem.com
APP="$BASE/releases/a1b2dd1"
HOST=pay.al-sadeem.com
USER_NAME=$(id -un)
DB=sadeempay_utf8
PGHOSTNAME=10.10.10.4
ROLE=sadeempay_stage
PORT=${PG_STAGE_PORT:-5432}
UPLOAD=${UPLOAD_DIR:-$(cd -- "$(dirname -- "$0")" && pwd -P)}
ARCH=AL-SADEEM-a1b2dd1-staging.tar.gz
SITE=/etc/nginx/conf.d/sadeem-stage-a1b2dd1.conf
die(){ echo "STOP: $*" >&2; exit 1; }
needs(){ local x; for x in "$@"; do command -v "$x" >/dev/null || die "Missing: $x"; done; }
usage(){
cat <<'HELP'
Run with bash as a non-root deployment user with sudo. Put both files beside this script.
  bash sadeem-ct-8006-v7.sh setup-db # database CT only, once
  bash sadeem-ct-8006-v7.sh setup-php    # Debian/Ubuntu versioned CLI and FPM
  bash sadeem-ct-8006-v7.sh db-check     # read-only remote connection test via PHP PDO
  bash sadeem-ct-8006-v7.sh migrate      # explicit first migration on empty staging database only
  bash sadeem-ct-8006-v7.sh check        # inspect archive without installation
  bash sadeem-ct-8006-v7.sh install      # unpack and configure remote DB, no migrations
  bash sadeem-ct-8006-v7.sh status       # check routes, migrations and environment guards
  bash sadeem-ct-8006-v7.sh admin        # interactive first admin only if guards allow staging
  bash sadeem-ct-8006-v7.sh workers      # optional isolated queue + scheduler systemd unit
  bash sadeem-ct-8006-v7.sh nginx        # private app VM origin on port 8006 (prompts for both IPs)
  bash sadeem-ct-8006-v7.sh proxy        # print reverse-proxy location only, no changes
  bash sadeem-ct-8006-v7.sh stop         # disable only services and Nginx config created here
  bash sadeem-ct-8006-v7.sh start        # restart previously installed worker units
Optional environment: UPLOAD_DIR, PG_STAGE_PORT, EXPECTED_SHA256, FPM_SOCKET.
Set APP_IP and PROXY_IP for nginx or enter them when asked. Use nginx-local only for loopback.
No production provider activation. No system package installation or automatic DNS changes.
HELP
}
safe_user(){
 (( EUID != 0 )) || die 'Run as a regular deployment user, not root.'
 needs sudo
 [[ $PORT =~ ^[1-9][0-9]{0,4}$ ]] && (( PORT <= 65535 )) || die 'Invalid PG_STAGE_PORT'
}
verify(){
 needs sha256sum python3
 [[ -f "$UPLOAD/$ARCH" && -f "$UPLOAD/$ARCH.sha256" ]] || die "Missing transfer files in $UPLOAD"
 local expected name actual
 read -r expected name < "$UPLOAD/$ARCH.sha256" || [[ -n ${name:-} ]]
 [[ $expected =~ ^[A-Fa-f0-9]{64}$ && ${name%$'\r'} == "$ARCH" ]] || die 'Invalid checksum file'
 actual=$(sha256sum "$UPLOAD/$ARCH" | cut -d' ' -f1)
 [[ $actual == "${expected,,}" ]] || die 'Archive SHA-256 mismatch'
 if [[ -n ${EXPECTED_SHA256:-} ]]; then [[ $actual == "${EXPECTED_SHA256,,}" ]] || die 'Mismatch against Windows digest'; fi
 echo "SHA256: $actual"
 python3 - "$UPLOAD/$ARCH" "$REV" "${1:-}" <<'PY'
import tarfile,sys,hashlib,re,pathlib,shutil
path,rev,target=sys.argv[1:]
def require(ok,why):
    if not ok: raise SystemExit("STOP: "+why)
with tarfile.open(path,'r:gz') as t:
    files={}
    total=0
    for i in t:
        n=i.name
        total+=i.size
        require(total<1024**3 and len(files)<30000,'archive size')
        require(i.isfile() and n not in files and not any(x in ('','.','..') or x.startswith('.env') for x in n.split('/')) and not any(c in n for c in '\r\n\\'),'unsafe archive member')
        require(n.split('/')[0] not in {'vendor','storage','node_modules','.git'} and not n.startswith(('bootstrap/cache/','public/storage/')),'runtime data')
        files[n]=i
    required={'RELEASE.txt','FILES.sha256','artisan','public/index.php','public/build/manifest.json','composer.lock','composer.json','database/baseline.sql','bootstrap/app.php'}
    require(required<=files.keys(),'missing inputs')
    data=lambda n:t.extractfile(files[n]).read()
    require(('Git '+rev) in data('RELEASE.txt').decode().splitlines(),'wrong release')
    require(hashlib.sha256(data('database/baseline.sql')).hexdigest()=='081f5eed4109edbdac0d076782c326b8ff3cc246fab07095342aa209d52bdb25','SQL mismatch')
    sums={}
    for line in data('FILES.sha256').decode().splitlines():
        h,n=line.split('  ',1)
        require(n not in sums and re.fullmatch('[a-f0-9]{64}',h),'manifest conflict')
        sums[n]=h
    require(set(sums)==set(files)-{'FILES.sha256'},'manifest incomplete')
    for n,i in files.items():
        if n in sums: require(hashlib.sha256(data(n)).hexdigest()==sums[n],'checksum failure: '+n)
    if target:
        dest=pathlib.Path(target)
        require(not any(dest.iterdir()),'nonempty destination')
        for n,i in files.items():
            p=dest/n
            p.parent.mkdir(parents=True,exist_ok=True)
            with t.extractfile(i) as src,p.open('xb') as out: shutil.copyfileobj(src,out)
    print('PASS archive, release, baseline SQL and',len(sums),'manifest entries')
PY
}
revision_ok(){
 # Accept only the pinned Git line, with LF or CRLF. Never rewrite signed files.
 grep -Fqx -e "Git $REV" -e "Git $REV"$'\r' RELEASE.txt
}
ask_pass(){
 local reply
 IFS= read -r -s -p "New/current password for $ROLE on $PGHOSTNAME: " reply </dev/tty || die "Password input interrupted"
 echo >&2
 [[ -n $reply && $reply != *"'"* && $reply != *'\'* && $reply != *$'\r'* ]] || die "Use a nonempty password without single quotes, CR or backslashes."
 pass=$reply
}
db_probe(){
 echo "WARNING: PostgreSQL TLS disabled. Isolated staging only." >&2
 "$PHP_BIN" -r 'exit(extension_loaded("pdo_pgsql") ? 0 : 1);' || die 'Install php-pgsql for this PHP version'
 local result rc
 echo "Checking PostgreSQL $PGHOSTNAME:$PORT/$DB (read only)..."
 result=$(printf '%s' "$pass" | "$PHP_BIN" -d display_errors=stderr -r '
 try {
  [$file,$host,$port,$db,$role]=$argv;
  $pdo=new PDO("pgsql:host=$host;port=$port;dbname=$db;sslmode=disable;connect_timeout=8",$role,stream_get_contents(STDIN),[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION]);
  $pdo->exec("BEGIN READ ONLY");
  if ($pdo->query("SHOW server_encoding")->fetchColumn()!=="UTF8") {fwrite(STDERR,"Expected UTF8 database\n");exit(5);}
  $r=$pdo->query("SELECT current_database(),current_user,
   has_database_privilege(current_database(),\x27CREATE\x27)::int,
   has_schema_privilege(\x27public\x27,\x27CREATE\x27)::int,
   (SELECT count(*) FROM pg_namespace WHERE nspname NOT LIKE \x27pg_%\x27 AND nspname NOT IN (\x27information_schema\x27,\x27public\x27)),
   (SELECT count(*) FROM pg_class WHERE relnamespace=\x27public\x27::regnamespace),
   (SELECT rolsuper::int FROM pg_roles WHERE rolname=current_user)")->fetch(PDO::FETCH_NUM);
  $pdo->rollBack();
  if ($r[0]!==$db || $r[1]!==$role) {fwrite(STDERR,"Wrong DB identity\n"); exit(2);}
  $success="PASS verified PostgreSQL connection. DB=$db, user=$role, extra schemas=$r[4], public relations=$r[5]\n";
  if ((int)$r[6]) {fwrite(STDERR,"Refusing superuser role. Use a dedicated restricted account.\n");exit(3);}
  if (($argv[5]??"")==="fresh" && (!(int)$r[2] || !(int)$r[3] || (int)$r[4] || (int)$r[5])) {
    fwrite(STDERR,"STOP: database is not empty or CREATE privileges are missing. No migrations.\n");exit(4);
  }
  echo $success;
 } catch(Throwable $e) {
  $m=$e->getMessage();
  $reason=preg_match("/certificate|ssl|tls/i",$m)?"PostgreSQL may require TLS. Check server access policy.":(preg_match("/authentication|password/i",$m)?"authentication failed":"check DNS, PostgreSQL TCP proxy, port, database and access policy");
  fwrite(STDERR,"Connection failed: $reason\n"); exit(1);
 }
 ' "$PGHOSTNAME" "$PORT" "$DB" "$ROLE" "${1:-check}") || { rc=$?; die "PostgreSQL check failed (exit $rc). No migrations executed."; }
 [[ $result == "PASS verified PostgreSQL connection."* ]] || die 'PHP did not confirm PostgreSQL connectivity.'
 echo "$result"
}
artisan(){ env -u DB_URL -u DATABASE_URL -u DB_PASSWORD -u APP_KEY APP_ENV=staging APP_DEBUG=false DB_CONNECTION=pgsql DB_HOST="$PGHOSTNAME" DB_SSLMODE=disable DB_PORT="$PORT" DB_DATABASE="$DB" DB_USERNAME="$ROLE" QUEUE_CONNECTION=database "$PHP_BIN" artisan "$@"; }
enter(){
 safe_user
 [[ -f "$APP/.env" && -f "$APP/RELEASE.txt" ]] || die 'Run install first'
 cd "$APP"
 grep -Fqx "DB_HOST=$PGHOSTNAME" .env && grep -qx "DB_USERNAME=$ROLE" .env && grep -qx "DB_SSLMODE=disable" .env || die 'Wrong remote settings'
 [[ ! -e bootstrap/cache/config.php ]] || die 'Cached configuration found, inspect it before continuing'
 revision_ok && grep -qx 'APP_ENV=staging' .env && grep -qx "DB_DATABASE=$DB" .env && grep -qx "DB_PORT=$PORT" .env || die 'Unexpected release or environment'
}
guard(){
 if grep -Ei 'environment\(.*(local|testing)' app/Models/User.php | grep -qv staging; then
   echo 'WARNING: possible local/testing-only dashboard policy. Review before exposing staging. Do not set APP_ENV=local.'
   return 1
 fi
}
permissions(){
 sudo chgrp -R www-data "$APP"
 sudo chmod -R g+rX,o-rwx "$APP"
 sudo chmod -R g+rwX storage bootstrap/cache
 sudo find storage bootstrap/cache -type d -exec chmod g+s {} +
 chmod 640 .env
}
install_release(){
 safe_user
 needs composer openssl getent
 getent group www-data >/dev/null || die 'www-data group unavailable'
 verify
 "$PHP_BIN" -r 'if(PHP_VERSION_ID<80200)exit(1);foreach(["pdo_pgsql","bcmath","intl","mbstring","openssl","fileinfo","dom","curl"] as $e)if(!extension_loaded($e)){echo "Missing PHP extension $e\n";exit(1);}'
 sudo -v
 [[ ! -L $BASE && ! -L "$BASE/releases" && ! -L $APP ]] || die 'Unexpected deployment symlink'
 if [[ ! -d $APP ]]; then
   for dir in "$BASE" "$BASE/releases"; do
     [[ -d $dir ]] || sudo mkdir -m 0755 "$dir"
     sudo -u www-data test -x "$dir" || die "www-data cannot traverse $dir"
   done
   sudo mkdir "$APP"
   sudo chown "$USER_NAME:www-data" "$APP"
   verify "$APP"
   touch "$APP/.stage02b"
 fi
 cd "$APP"
 [[ -f .stage02b && -O .stage02b && ! -L .env ]] || die 'Existing unrecognized release. No overwrite.'
 revision_ok || die 'Wrong revision'
 sha256sum --quiet -c FILES.sha256
 mkdir -p storage/framework/{cache/data,sessions,views} storage/logs storage/app/{private,public} bootstrap/cache
 "$PHP_BIN" "$(type -P composer)" check-platform-reqs --lock --no-dev
 "$PHP_BIN" "$(type -P composer)" install --no-dev --no-interaction --prefer-dist --optimize-autoloader --no-scripts --no-plugins
 "$PHP_BIN" "$(type -P composer)" check-platform-reqs --no-dev
 local pass key existing
 if [[ ! -e .env ]]; then
   ask_pass
   db_probe
   key=$(openssl rand -base64 32)
   (umask 077; set -C; cat > .env <<ENV
APP_NAME="AL-SADEEM LLC"
APP_ENV=staging
APP_DEBUG=false
APP_URL=https://$HOST
APP_KEY=base64:$key
DB_CONNECTION=pgsql
DB_HOST=$PGHOSTNAME
DB_SSLMODE=disable
DB_PORT=$PORT
DB_DATABASE=$DB
DB_USERNAME=$ROLE
DB_PASSWORD='$pass'
SESSION_DRIVER=file
SESSION_ENCRYPT=true
SESSION_SECURE_COOKIE=true
SESSION_LIFETIME=30
QUEUE_CONNECTION=database
CACHE_STORE=file
LOG_CHANNEL=single
MAIL_MAILER=log
QICARD_ENABLED=false
QICARD_SANDBOX_ENABLED=false
QICARD_PRODUCTION_ENABLED=false
QI_USERNAME=
QI_PASSWORD=
QI_TERMINAL=
QI_PUBLIC_KEY_PATH=
QI_FINISH_URL=
QI_NOTIFICATION_URL=
WEBHOOK_HOSTS=
WEBHOOK_KEYS='{}'
ENV
   )
   unset pass key
 fi
 enter
 [[ ! -e bootstrap/cache/config.php ]] || die 'Unexpected cached config'
 permissions
 umask 007
 artisan package:discover --no-interaction
 artisan filament:assets --no-interaction
 echo 'Files installed. No migrations run. Use migrate only for an empty staging DB.'
}
migrate_remote(){
 enter
 [[ ! -e .stage-ready ]] || die 'Already migrated. Use status.'
 local pass confirm
 pass=$(sed -n "s/^DB_PASSWORD='\(.*\)'$/\1/p" .env)
 [[ -n $pass ]] || die 'Check .env'
 db_probe fresh
 unset pass
 read -r -p "Type sadeempay_utf8 to initialize the empty STAGING database on $PGHOSTNAME: " confirm
 [[ $confirm == "$DB" ]] || die 'Cancelled'
 artisan migrate --force --no-interaction
 artisan migrate:status
 permissions
 touch .stage-ready
 echo "Prepared $APP, staging only. No Nginx or DNS change."
 guard || true
}
ready(){ enter; [[ -f .stage-ready ]] || die 'Install incomplete'; }
units(){
 local kind cmd file
 for kind in queue scheduler; do
   file="/etc/systemd/system/sadeem-a1b2dd1-$kind.service"
   [[ ! -e $file && ! -L $file ]] || die "Unit already exists: $file"
 done
 for kind in queue scheduler; do
   file="/etc/systemd/system/sadeem-a1b2dd1-$kind.service"
   cmd='schedule:work'
   [[ $kind != queue ]] || cmd='queue:work database --tries=1 --timeout=60 --sleep=3'
   sudo tee "$file" >/dev/null <<UNIT
# AL-SADEEM-STAGE-a1b2dd1
[Unit]
Description=AL-SADEEM isolated staging $kind
After=network-online.target
[Service]
User=www-data
Group=www-data
WorkingDirectory=$APP
Environment=APP_ENV=staging APP_DEBUG=false
ExecStart=${PHP_BIN} artisan $cmd
Restart=always
RestartSec=5
TimeoutStopSec=100
UMask=0007
NoNewPrivileges=true
PrivateTmp=true
[Install]
WantedBy=multi-user.target
UNIT
 done
 sudo systemctl daemon-reload
 sudo systemctl enable --now sadeem-a1b2dd1-{queue,scheduler}.service
 sleep 2
 for kind in queue scheduler; do sudo systemctl is-active "sadeem-a1b2dd1-$kind.service"; done
}
ip_private(){
 python3 - "$1" <<'PY'
from ipaddress import IPv4Address,IPv4Network
import sys
ip=IPv4Address(sys.argv[1])
if not any(ip in IPv4Network(x) for x in ['10.0.0.0/8','172.16.0.0/12','192.168.0.0/16']):sys.exit('Expected private IPv4')
PY
}
nginx_setup(){
 ready
 needs curl python3
 local bind=127.0.0.1 proxy=127.0.0.1 sock ver
 if [[ -e $SITE || -L $SITE ]]; then
   die "Existing file: $SITE. Review its listen directive before changing it. No overwrite."
 fi
 if [[ -n ${APP_IP:-} || -n ${PROXY_IP:-} ]]; then
   bind=${APP_IP:?Set private APP_IP}
   proxy=${PROXY_IP:?Set private PROXY_IP}
   ip_private "$bind"; ip_private "$proxy"
   [[ $bind != "$proxy" ]] || die 'VM addresses must differ'
   guard || die 'Keep staging private until permissions reviewed'
 fi
 ver=$( "$PHP_BIN" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
 sock=/run/php/php$ver-fpm.sock
 [[ $sock =~ ^/run/php/[a-zA-Z0-9_.-]+\.sock$ && -S $sock ]] || die "Check PHP-FPM socket: $sock"
 sudo nginx -t
 [[ ! -e $SITE && ! -L $SITE ]] || die 'Nginx file exists, refusing overwrite'
 sudo tee "$SITE" >/dev/null <<NGINX
# AL-SADEEM-STAGE-a1b2dd1
server {
    listen $bind:8006;
    server_name $HOST;
    root $APP/public;
    index index.php;
    allow $bind;
    allow $proxy;
    deny all;
    location / { try_files \$uri \$uri/ /index.php?\$query_string; }
    location = /index.php {
        include /etc/nginx/fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root/index.php;
        fastcgi_param HTTPS on;
        fastcgi_param HTTP_X_FORWARDED_PROTO https;
        fastcgi_pass unix:$sock;
    }
    location ~* \\.php { return 404; }
    location ~ /\\. { deny all; }
}
NGINX
 if ! sudo nginx -t || ! sudo systemctl reload nginx; then
   sudo mv "$SITE" "$SITE.disabled-$(date +%s)"
   die 'Nginx test/reload failed. Candidate disabled.'
 fi
 sleep 1
 if ! curl --noproxy '*' -fsS --max-time 10 -H "Host: $HOST" "http://$bind:8006/up" -o /dev/null; then
   sudo mv "$SITE" "$SITE.disabled-$(date +%s)"
   sudo nginx -t && sudo systemctl reload nginx
   die 'Origin health check failed. Candidate disabled.'
 fi
 echo "Origin responds on $bind:8006. This does not verify dashboard login or provider access."
}
stop_stage(){
 safe_user
 local file
 for file in /etc/systemd/system/sadeem-a1b2dd1-{queue,scheduler}.service; do
   if [[ -f $file ]] && sudo grep -qx '# AL-SADEEM-STAGE-a1b2dd1' "$file"; then
     sudo systemctl disable --now "$(basename "$file")"
   fi
 done
 if [[ -f $SITE ]] && sudo grep -qx '# AL-SADEEM-STAGE-a1b2dd1' "$SITE"; then
   sudo mv "$SITE" "$SITE.disabled-$(date +%s)"
   sudo nginx -t
   sudo systemctl reload nginx
 fi
 echo 'Release and database retained.'
}
# Run only on the database CT. No changes to pre-existing roles.
if [[ ${1:-} == setup-db ]]; then
  needs psql
  localcmd=()
  if (( EUID == 0 )); then
    localcmd=(runuser -u postgres --)
  elif [[ $USER_NAME != postgres ]]; then
    localcmd=(sudo -u postgres --)
  fi
  cd /tmp
  echo "Creating a new isolated UTF8 staging database and login on this CT."
  pg_local(){ "${localcmd[@]}" psql -X -h /var/run/postgresql -p 5432 -U postgres -v ON_ERROR_STOP=1 "$@"; }
  busy=$(pg_local -d postgres -Atc "SELECT EXISTS(SELECT FROM pg_roles WHERE rolname='sadeempay_stage') OR EXISTS(SELECT FROM pg_database WHERE datname='sadeempay_utf8')")
  [[ $busy == f ]] || die 'Role or DB already exists. No overwrite.'
  pg_local -d postgres -c "CREATE DATABASE sadeempay_utf8 OWNER postgres TEMPLATE template0 ENCODING 'UTF8' LC_COLLATE 'C' LC_CTYPE 'C'"
  pg_local -d postgres -c 'REVOKE ALL ON DATABASE sadeempay_utf8 FROM PUBLIC'
  echo "Use a fresh password without single quotes or backslashes."
  pg_local -d sadeempay_utf8 -1 \
    -c 'CREATE ROLE sadeempay_stage LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS' \
    -c 'SET LOCAL password_encryption = "scram-sha-256"' \
    -c '\password sadeempay_stage' \
    -c 'DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_authid WHERE rolname=$r$sadeempay_stage$r$ AND rolpassword IS NOT NULL) THEN RAISE EXCEPTION USING MESSAGE=$r$Missing password$r$; END IF; END $$;' \
    -c 'GRANT CONNECT, CREATE ON DATABASE sadeempay_utf8 TO sadeempay_stage' \
    -c 'REVOKE CREATE ON SCHEMA public FROM PUBLIC' \
    -c 'GRANT USAGE, CREATE ON SCHEMA public TO sadeempay_stage'
  echo "PASS staging role created"
  exit 0
fi
# Project-only PHP selection. Never change update-alternatives or Composer constraints.
pick_php(){
 local v
 for v in 8.4 8.3 8.2; do
   if [[ -x /usr/bin/php$v && -x /usr/sbin/php-fpm$v ]]; then
     PHP_VER=$v
     PHP_BIN=/usr/bin/php$v
     return 0
   fi
 done
 return 1
}
use_php(){
 pick_php || die 'Run bash sadeem-ct-8006-v7.sh setup-php first'
 [[ $("$PHP_BIN" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;') == "$PHP_VER" ]] || die 'Unexpected PHP binary'
 echo "AL-SADEEM staging PHP $PHP_VER ($PHP_BIN)" >&2
}
setup_php(){
 safe_user
 needs apt-get apt-cache sudo systemctl
 local v pkg candidate
 local -a packages missing
 if ! pick_php; then
   sudo apt-get update
   PHP_VER=''
   for v in 8.4 8.3 8.2; do
     candidate=$(LC_ALL=C apt-cache policy "php$v-fpm" | awk '/Candidate:/{print $2}')
     if [[ -n $candidate && $candidate != '(none)' ]]; then PHP_VER=$v; break; fi
   done
   [[ -n $PHP_VER ]] || die 'No compatible PHP-FPM candidate in configured repositories. Run cat /etc/os-release and apt-cache policy php8.4-fpm php8.3-fpm php8.2-fpm'
 fi
 packages=(php"$PHP_VER"-{cli,fpm,pgsql,bcmath,intl,mbstring,xml,curl,zip})
 missing=()
 for pkg in "${packages[@]}"; do
   if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null || true) != 'install ok installed' ]]; then missing+=("$pkg"); fi
 done
 if (( ${#missing[@]} )); then
   sudo apt-get --no-remove install "${missing[@]}"
 fi
 use_php
 sudo systemctl enable --now "php$PHP_VER-fpm"
 sudo systemctl reload "php$PHP_VER-fpm"
 [[ -S /run/php/php$PHP_VER-fpm.sock ]] || die 'Check the PHP-FPM pool socket'
 "$PHP_BIN" -r 'foreach(["pdo_pgsql","bcmath","intl","mbstring","openssl","fileinfo","dom","curl","zip"] as $e) if(!extension_loaded($e)){echo "Missing PHP extension $e\n";exit(1);}'
 echo "PASS PHP $PHP_VER CLI and FPM socket"
}
case ${1:-help} in
 setup-php) setup_php; exit 0 ;;
 db-check|install|migrate|status|admin|workers|nginx|nginx-local) use_php ;;
esac
case ${1:-help} in
 check) verify ;;
 db-check) safe_user; ask_pass; db_probe; unset pass ;;
 install) install_release ;;
 migrate) migrate_remote ;;
 status) ready; artisan migrate:status; artisan route:list --path=qi; guard || true ;;
 admin) ready; guard || die 'Inspect staging permissions first'; read -rp 'Admin email: ' email; artisan sadeem:admin "$email" ;;
 workers) ready; units ;;
 nginx)
   if [[ -t 0 ]]; then
     [[ -n ${APP_IP:-} ]] || read -rp 'Application VM private IPv4: ' APP_IP
     [[ -n ${PROXY_IP:-} ]] || read -rp 'Reverse proxy VM private IPv4: ' PROXY_IP
   fi
   [[ -n ${APP_IP:-} && -n ${PROXY_IP:-} ]] || die 'Set APP_IP and PROXY_IP for private access'
   nginx_setup ;;
 nginx-local) APP_IP= PROXY_IP= nginx_setup ;;
 proxy)
   ip_private "${APP_IP:?Set APP_IP to the private address of the application VM}"
   cat <<NGINX
# Sample only for the existing HTTPS server_name $HOST on the proxy VM.
# Keep staging behind restricted access. Do not replace the main site.
location / {
    proxy_pass http://$APP_IP:8006;
    proxy_set_header Host $HOST;
    proxy_set_header X-Forwarded-Proto https;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Real-IP \$remote_addr;
}
NGINX
   ;;
 start) ready; sudo systemctl enable --now sadeem-a1b2dd1-{queue,scheduler}.service ;;
 stop) stop_stage ;;
 help|--help|-h) usage ;;
 *) usage; exit 2 ;;
esac
