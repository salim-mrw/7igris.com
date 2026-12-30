#!/usr/bin/env bash
set -euo pipefail
umask 027
app=/var/www/pay.al-sadeem.com/releases/a1b2dd1
v8="$(cd -- "$(dirname -- "$0")" && pwd -P)/sadeem-ct-8006-v8.sh"
mode=${1:-admin}
case "$mode" in admin|restore|check) ;; *) exit 2;; esac
[[ $EUID != 0 && -f "$v8" ]] || { echo 'Run as deployment user next to the V8 script'; exit 1; }
cd "$app"
[[ -f .stage-ready && ! -e bootstrap/cache/config.php && -O .stage02b ]] || { echo 'STOP: check staging installation'; exit 1; }
grep -Fxq 'APP_ENV=staging' .env && grep -Fxq 'APP_DEBUG=false' .env && grep -Fxq 'DB_DATABASE=sadeempay_utf8' .env && grep -Fxq 'DB_USERNAME=sadeempay_stage' .env || { echo 'STOP: staging settings mismatch'; exit 1; }
python3 - "$mode" <<'PY'
import re,sys,os,subprocess,tempfile,hashlib
from pathlib import Path
def check(ok,why):
    if not ok: sys.exit("STOP: "+why)
mode=sys.argv[1]
check('Git a1b2dd1663a63679c26aa5a777acd6b31e0164a6' in Path('RELEASE.txt').read_text().splitlines(),'unexpected release')
p=Path('app/Models/User.php')
bak=Path('.stage-user-original.php')
check(not p.is_symlink() and not bak.is_symlink() and p.owner()==__import__('getpass').getuser(),'unexpected ownership or link')
current=p.read_bytes()
original=bak.read_bytes() if bak.exists() else current
digest=hashlib.sha256(original).hexdigest()
check(any(line.split()==[digest,str(p)] for line in Path('FILES.sha256').read_text().splitlines()),'original User.php checksum mismatch')
text=original.decode()
policy=Path('app/Providers/Filament/AdminPanelProvider.php').read_text()
if mode!='restore':
    check('->multiFactorAuthentication(' in policy and re.search(r'isRequired\s*:\s*true',policy),'required MFA not confirmed')
    check(all(t in text for t in ['function allowed(', 'dashboard.view','is_active','admin_user_roles','role_permissions','permissions','canAccessPanel(']),'review access policy manually')
pat=r"""!app\(\)->environment\(\s*\[\s*['"]local['"]\s*,\s*['"]testing['"]\s*\]\s*\)(?=\s*\|\|\s*!\$this->is_active)"""
m=list(re.finditer(pat,text))
check(len(m)==1 and re.search(r'function allowed\(\s*string\s+\$code\s*\)[^{]*\{\s*if\s*\(\s*$',text[:m[0].start()]),'unexpected allowed() condition; no change')
replacement="""(!app()->environment(['local','testing']) && !(app()->environment('staging') && $code === 'dashboard.view'))"""
patched=(text[:m[0].start()]+replacement+text[m[0].end():]).encode()
check(current in [original,patched],'unrecognized edits')
target=original if mode=='restore' else patched
if current!=target:
    with tempfile.NamedTemporaryFile(dir=p.parent,delete=False,suffix='.php') as f:
        temp=Path(f.name)
        f.write(target)
    try:
        subprocess.run(['/usr/bin/php8.5','-l',str(temp)],check=True)
        if mode!='check':
            st=p.stat()
            if temp.stat().st_gid!=st.st_gid:
                subprocess.run(["sudo","chgrp","--reference="+str(p),str(temp)],check=True)
            os.chmod(temp,st.st_mode & 0o777)
            if not bak.exists():
                with bak.open('xb') as out: out.write(original)
            check(p.read_bytes()==current,'concurrent edit')
            os.replace(temp,p)
    finally: temp.unlink(missing_ok=True)
print('PASS policy',mode)
PY
if [[ "$mode" == admin ]]; then
  echo 'Staging dashboard only. Enter a new admin email and password.'
  exec bash "$v8" admin
fi
