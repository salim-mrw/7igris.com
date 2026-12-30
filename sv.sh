#!/usr/bin/env bash
set -euo pipefail
umask 027
app=/var/www/pay.al-sadeem.com/releases/a1b2dd1
mode=${1:-apply}
case "$mode" in apply|restore|check) ;; *) exit 2;; esac
[[ $EUID != 0 ]] || { echo 'Run as deployment user'; exit 1; }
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
check(bak.is_file(),'missing original from staging admin setup')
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
views=replacement.replace("$code === 'dashboard.view'", "in_array($code, ['dashboard.view','payments.view','ledger.view','audit.view'], true)")
expanded=(text[:m[0].start()]+views+text[m[0].end():]).encode()
check(current in [patched,expanded],'unexpected staging edits; no changes')
target=patched if mode=='restore' else expanded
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
            check(p.read_bytes()==current,'concurrent edit')
            os.replace(temp,p)
    finally: temp.unlink(missing_ok=True)
print('PASS policy',mode)
PY

echo '--- QiCard access conditions (source only) ---'
python3 - <<'ENDPY'
from pathlib import Path
import re
for p in [Path('app/Modules/Administration/Records.php'),*Path('app/Filament/Pages').glob('*.php')]:
    if p.name!='Records.php' and 'qicard' not in p.name.lower(): continue
    print(p)
    src=p.read_text()
    match=re.search(r'function\s+canAccess\s*\([^)]*\)[^{]*\{.*?^    \}',src,re.S|re.M)
    if match: print(match.group()[:1000])
    else: print('No direct canAccess method found')
    if p.name!='Records.php':
        for line in src.splitlines():
            if 'environment(' in line or '->allowed(' in line or 'class ' in line and 'extends' in line: print(line.strip()[:180])
ENDPY
