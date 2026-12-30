#!/usr/bin/env bash
set -euo pipefail
umask 027
cd /var/www/pay.al-sadeem.com/releases/a1b2dd1
[[ $EUID != 0 && -O .stage02b && -f .stage-ready && ! -e bootstrap/cache/config.php ]] || { echo 'STOP: check deployment user, release and config cache'; exit 1; }
grep -Fxq APP_ENV=staging .env && grep -Fxq APP_DEBUG=false .env && grep -Fxq DB_HOST=10.10.10.4 .env && grep -Fxq DB_DATABASE=sadeempay_utf8 .env && grep -Fxq DB_USERNAME=sadeempay_stage .env || { echo 'STOP: unexpected environment'; exit 1; }
grep -Fxq 'Git a1b2dd1663a63679c26aa5a777acd6b31e0164a6' <(tr -d '\r' <RELEASE.txt) || exit 1
read -rp 'Existing staging super_admin email (Qi simulation view only): ' email
export QI_OS_USER="$(id -un)" QI_CHECK_EMAIL="$email"
code=$(cat <<'PHP'
<?php
use Illuminate\Support\Facades\DB;
use App\Modules\Providers\Acceptance\Workflow;
require 'vendor/autoload.php';
$app=require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
function qiNeed($ok,$msg) { if (!$ok) throw new LogicException($msg); }
try {
    $email=strtolower(trim(getenv('QI_CHECK_EMAIL')));
    qiNeed(filter_var($email,FILTER_VALIDATE_EMAIL),'Invalid email');
    qiNeed($app->environment('staging') && config('app.debug')===false &&
        config('database.default')==='pgsql' && config('database.connections.pgsql.host')==='10.10.10.4' &&
        (string)config('database.connections.pgsql.port')==='5432','Unexpected runtime configuration');
    $changed=DB::transaction(function() use ($email) {
        DB::statement("SET LOCAL lock_timeout = '5s'");
        $db=DB::selectOne("select current_database() as db,current_user as usr,inet_server_addr()::text as addr,inet_server_port() as port,
          (to_regclass('qi_grants')=to_regclass('alsadeem.qi_grants'))::int as correct_table");
        qiNeed($db->db==='sadeempay_utf8' && $db->usr==='sadeempay_stage' && $db->addr==='10.10.10.4' && (int)$db->port===5432 && (int)$db->correct_table===1,'Unexpected database, role, server or grants schema');
        $users=App\Models\User::where('email',$email)->where('is_active',true)->lockForUpdate()->get();
        qiNeed($users->count()===1,'Expected one active account');
        $u=$users->first();
        $roles=DB::table('admin_user_roles as ur')->join('roles as r','r.id','ur.role_id')->where('ur.admin_user_id',$u->id)->pluck('r.name')->all();
        qiNeed($roles===['super_admin'] && $u->allowed('dashboard.view'),'Active staging super_admin with dashboard.view required');
        $rights=(new ReflectionClass(Workflow::class))->getConstant('RIGHTS');
        qiNeed(($rights['view']??null)==='dashboard.view','View policy changed');
        $grant=['admin_id'=>$u->id,'capability'=>'view'];
        $changed=!DB::table('alsadeem.qi_grants')->where($grant)->exists();
        if ($changed) {
            $required=DB::table('information_schema.columns')->where('table_schema','alsadeem')->where('table_name','qi_grants')->where('is_nullable','NO')->whereNull('column_default')->where('is_identity','NO')->where('is_generated','NEVER')->whereNotIn('column_name',['admin_id','capability'])->pluck('column_name')->all();
            foreach ($required as $field) {
                qiNeed(in_array($field,['created_at','granted_at','updated_at'],true),'Additional grant fields required: '.implode(', ',$required));
                $grant[$field]=now();
            }
            DB::table('alsadeem.qi_grants')->insert($grant);
            DB::table('alsadeem.audit_logs')->insert(['action'=>'staging.qi.view.granted','subject_type'=>'admin_users','subject_id'=>$u->id,
                'after_data'=>json_encode(['capability'=>'view','source'=>'deployment_cli','os_user'=>getenv("QI_OS_USER") ?: 'cli'])]);
        }
        auth()->setUser($u);
        qiNeed(Workflow::can('view'),'Workflow denied view');
        foreach(array_keys($rights) as $action) {
            if ($action!=='view') qiNeed(!Workflow::can($action),'Unexpected non-view permission');
        }
        return $changed;
    });
    echo $changed ? "Qi view grant: CREATED\n" : "Qi view grant: ALREADY PRESENT\n";
    echo "Workflow view: YES\nOther Workflow actions: DENIED\n";
} catch(Throwable $e) {
    $reason=get_class($e)===LogicException::class ? $e->getMessage() : get_class($e).' code '.$e->getCode();
    fwrite(fopen('php://stderr','w'),"STOP: ".$reason."\n");
    exit(1);
}
PHP
)
printf '%s\n' "$code" | /usr/bin/php8.5 -l
printf '%s\n' "$code" | /usr/bin/php8.5
