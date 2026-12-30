#!/usr/bin/env bash
set -euo pipefail
umask 027
cd /var/www/pay.al-sadeem.com/releases/a1b2dd1
mode=${1:-apply}
case "$mode" in apply|check|restore) ;; *) exit 2;; esac
[[ $EUID != 0 && -O .stage02b && -f .stage-ready && ! -e bootstrap/cache/config.php ]] || { echo 'STOP: check deployment user, release and config cache'; exit 1; }
grep -Fxq APP_ENV=staging .env && grep -Fxq APP_DEBUG=false .env && grep -Fxq DB_HOST=10.10.10.4 .env && grep -Fxq DB_DATABASE=sadeempay_utf8 .env && grep -Fxq DB_USERNAME=sadeempay_stage .env || { echo 'STOP: unexpected environment'; exit 1; }
if [[ $mode != restore ]]; then
 read -rp 'Existing admin email: ' email
 [[ -n $email ]] || exit 1
fi
python3 - "$mode" <<'PY'
from pathlib import Path
import re,sys,os,hashlib,tempfile,subprocess
def require(ok,msg):
    if not ok:sys.exit("STOP: "+msg)
mode=sys.argv[1]
require('Git a1b2dd1663a63679c26aa5a777acd6b31e0164a6' in Path('RELEASE.txt').read_text().splitlines(),'unexpected revision')
p=Path('app/Modules/Providers/Acceptance/Workflow.php')
bak=Path('.qi-workflow-before-view.bak')
require(not bak.is_symlink() and not p.is_symlink() and p.stat().st_uid==os.getuid(),'unexpected owner or link')
cur=p.read_bytes()
src=bak.read_bytes() if bak.exists() else cur
require(any(line.split()==[hashlib.sha256(src).hexdigest(),str(p)] for line in Path('FILES.sha256').read_text().splitlines()),'workflow does not match original manifest')
s=src.decode()
i=s.index('public static function can(string $action): bool')
j=s.index('public static function permit(',i)
body=s[i:j]
for token in ['self::RIGHTS[$action]',"$u->allowed(self::RIGHTS[$action])","$grants->contains('view')","$grants->contains($action)","$u->allowed('dashboard.view')","DB::getDriverName() !== 'pgsql'","alsadeem.qi_grants"]:
    require(token in body,'unexpected access checks')
old="""!app()->environment(['local', 'testing']) ||
            ! in_array(config('database.connections.pgsql.host'), ['127.0.0.1', 'localhost'], true)"""
squash=lambda x:re.sub(r'\s+','',x)
a=body.index('!app()->environment(') if '!app()->environment(' in body else body.index('! app()->environment(')
b=body.index('||',body.index('in_array(',a))
require(squash(body[a:b])==squash(old),'unexpected environment conditions')
new="""!(
                (app()->environment(['local', 'testing']) && in_array(config('database.connections.pgsql.host'), ['127.0.0.1', 'localhost'], true))
                || ($action === 'view' && app()->environment('staging') && config('app.debug') === false
                    && config('database.default') === 'pgsql'
                    && config('database.connections.pgsql.host') === '10.10.10.4'
                    && (string) config('database.connections.pgsql.port') === '5432'
                    && config('database.connections.pgsql.database') === 'sadeempay_utf8'
                    && config('database.connections.pgsql.username') === 'sadeempay_stage')
            ) """
patched=(s[:i+a]+new+s[i+b:]).encode()
require(cur in (src,patched),'unexpected local edits')
target=src if mode=='restore' else patched
if cur!=target:
    with tempfile.NamedTemporaryFile(dir=p.parent,delete=False,suffix='.php') as tmp:
        tmp.write(target)
        t=Path(tmp.name)
    try:
        subprocess.run(['/usr/bin/php8.5','-l',str(t)],check=True)
        if mode=='apply' or mode=='restore':
            if not bak.exists():
                with bak.open('xb') as out:out.write(src)
            if t.stat().st_gid!=p.stat().st_gid:subprocess.run(['sudo','chgrp','--reference='+str(p),str(t)],check=True)
            os.chmod(t,0o640)
            require(p.read_bytes()==cur,'file changed')
            os.replace(t,p)
    finally:t.unlink(missing_ok=True)
print('Workflow policy:',mode)
PY
[[ $mode != restore ]] || exit 0
export QI_CHECK_EMAIL="$email"
/usr/bin/php8.5 <<'PHP'
<?php
use Illuminate\Support\Facades\DB;
use App\Modules\Providers\Acceptance\Workflow;
require 'vendor/autoload.php';
$app=require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
if (!$app->environment('staging') || config('app.debug') || config('database.default') !== 'pgsql' || config('database.connections.pgsql.host') !== '10.10.10.4') exit(1);
DB::beginTransaction();
DB::statement('SET TRANSACTION READ ONLY');
try {
 $id=DB::selectOne('select current_database() as db, current_user as usr');
 if ($id->db !== 'sadeempay_utf8' || $id->usr !== 'sadeempay_stage') throw new RuntimeException('Unexpected database');
 $u=App\Models\User::where('email',strtolower(trim(getenv('QI_CHECK_EMAIL'))))->first();
 if (!$u) throw new RuntimeException('Account not found');
 $rights=(new ReflectionClass(Workflow::class))->getConstant('RIGHTS');
 $right=$rights['view']??null;
 if (!is_string($right)) throw new RuntimeException('Unknown view right');
 $role=DB::table('admin_user_roles as ur')->join('role_permissions as rp','rp.role_id','ur.role_id')->join('permissions as p','p.id','rp.permission_id')->where('ur.admin_user_id',$u->id)->where('p.code',$right)->exists();
 $grant=DB::table('alsadeem.qi_grants')->where('admin_id',$u->id)->where('capability','view')->exists();
 echo "Required permission: $right\n";
 foreach (['Role permission'=>$role,'User policy'=>$u->allowed($right),'Dashboard'=>$u->allowed('dashboard.view'),'Qi view grant'=>$grant] as $label=>$ok) echo "$label: ".($ok?'YES':'NO')."\n";
 auth()->setUser($u);
 $ok=Workflow::can('view');
 echo 'Workflow view: '.($ok?'YES':'NO')."\n";
} catch(Throwable $e) {
 echo 'Check incomplete: '.get_class($e)."\n"; $ok=false;
} finally { DB::rollBack(); }
exit($ok?0:3);
PHP
