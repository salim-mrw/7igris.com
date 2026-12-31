#!/usr/bin/env bash
set -euo pipefail
cd /var/www/pay.al-sadeem.com/releases/a1b2dd1-production
mode=${1:-check}
case "$mode" in
 check) ;;
 lookup|recover) [[ ${2:-} =~ ^[a-zA-Z0-9_-]{1,100}$ ]] || { echo "Supply QiCard paymentId, not requestId."; exit 1; } ;;
 *) echo "Usage: bash qi-check.sh [check | lookup PAYMENT_ID | recover PAYMENT_ID]"; exit 1;;
esac
sudo -v
code=$(cat <<'PHP'
use App\Modules\Providers\Acceptance\{Gateway,MerchantTrial as Trial,TrialCodec};
use Illuminate\Support\Facades\{DB,Http};
use App\Modules\Applications\Registry;
function need($b,$msg){if(!$b)throw new RuntimeException($msg,98765);}
function inspectStatus($r,$pid,$d){
    need(($d['requestId']??null)===$r->request_id,'requestId mismatch');
    need(($d['paymentId']??null)===$pid,'paymentId mismatch');
    need(($d['currency']??null)==='IQD' && Gateway::amount($d['amount']??null,$r->amount),'amount/currency mismatch');
    need(($d['canceled']??null)===false,'canceled or unknown');
    need(in_array($d['status']??null,['SUCCESS','CREATED'],true),'status not eligible');
    if($d['status']==='CREATED')need(Gateway::checkout($pid,$d['formUrl']??null),'formUrl absent or unexpected. Do not use an unverified URL.');
    else { $bound=clone $r; $bound->payment_id=$pid; need(Trial::result($bound,'status',$d,true)['state']==='complete','payment confirmation mismatch'); }
    return $d['status'];
}
try{
 require 'vendor/autoload.php';
 $app=require 'bootstrap/app.php';
 $app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
 require_once 'app/Modules/Providers/Acceptance/MerchantTrial.php';
 need(Trial::stage() && Gateway::inquiryOnly() && !in_array(false,Gateway::checks(),true),'Sandbox configuration not ready');
 need(Trial::BASE==='https://uat-sandbox-3ds-api.qi.iq/api/v1/payment','endpoint mismatch');
 $q=Gateway::config();
 $mode=$argv[1];$pid=$argv[2];
 $r=Trial::cases()->where(['scenario'=>'payment','merchant'=>'SB-42b93439-0c29-41b9-bf58-5e4216e1ce7b'])->first();
 if(!$r){
   $rows=Trial::cases()->where(['scenario'=>'payment','state'=>'review','reason'=>'response_mismatch'])->whereNull('payment_id')->limit(2)->get();
   need($rows->count()===1,'No unique payment in review');$r=$rows->first();
 }
 echo "SADEEMHOST Sandbox | requestId=$r->request_id | $r->amount IQD | created=$r->created_at\n";
 echo "State=$r->state | reason=$r->reason | paymentId=".($r->payment_id??'missing')."\n";
 $codec=new TrialCodec();
 $sample=$codec->decode('{"paymentId":"demo","amount":10000.00,"currency":"IQD"}');
 need(Gateway::amount($sample['amount']??null,10000),'local JSON codec failed');
 echo "Local decimal JSON OK\n";
 $http=Http::withOptions(['verify'=>true])->withoutRedirecting()->connectTimeout(5)->timeout(15)->acceptJson();
 if($mode==='check'){
    $url='https://uat-sandbox-3ds-api.qi.iq/';
    $resp=$http->head($url);
    echo "VM -> Sandbox HTTPS reachable, HEAD / HTTP ".$resp->status()." (no credentials, no payment submitted).\n";
    echo "This does not prove the earlier request reached QiCard. Ask QiCard for paymentId matching the requestId above.\n";
    exit;
 }
 need($r->request_id==='d9360786-610c-4011-b0a0-4eb8cb7b086c' && (string)$r->amount==='10000' && (string)$q['amount']==='10000','Different request or amount');
 need($r->state==='review' && $r->reason==='response_mismatch' && !$r->payment_id && !$r->operation_id && !$r->notice && !$r->verified_at,'Not an unresolved create');
 need(Gateway::id($pid) && strcasecmp($pid,$r->request_id)!==0 && !str_starts_with(strtoupper($pid),'SIM-'),'Use the actual provider paymentId');
 $resp=$http->withBasicAuth($q['username'],$q['password'])->withHeaders(['X-Terminal-Id'=>$q['terminal']])->get(Trial::BASE.'/'.$pid.'/status');
 echo "Status GET HTTP ".$resp->status()."\n";
 need($resp->ok(),'No successful inquiry. No changes.');
 $d=$codec->decode($resp->body());
 $state=inspectStatus($r,$pid,$d);
 echo "Matched request, amount, currency and paymentId. Sandbox status: $state\n";
 if($mode==='lookup')exit;
 DB::transaction(function()use($r,$pid,$state){
   $now=Trial::cases()->where(['id'=>$r->id,'request_id'=>$r->request_id,'amount'=>$r->amount,'scenario'=>'payment','state'=>'review','reason'=>'response_mismatch','generation'=>$r->generation])->whereNull('payment_id')->whereNull('operation_id')->whereNull('verified_at')->whereNull('notice')->lockForUpdate()->first();
   need($now && Trial::stage() && Gateway::inquiryOnly(),'State changed');
   $next=$state==='CREATED'?'created':'waiting';
   Trial::cases()->where('id',$r->id)->update(['payment_id'=>$pid,'checkout'=>$state==='CREATED'?Trial::BASE.'/'.$pid:null,'state'=>$next,'payment_status'=>$state,'reason'=>null,'updated_at'=>now(),'generation'=>$now->generation+1]);
   DB::table('qi_trial_events')->insert(['case_id'=>$r->id,'event'=>'matched_provider_id','state'=>$next,'status'=>$state]);
   Registry::audit('trial.matched_provider_id','qi_trial_cases',$r->id,['state'=>$next]);
 });
 echo "Sandbox reference restored. Refresh the dashboard. No new payment or ledger entry.\n";
}catch(Throwable $e){
 $msg=$e->getCode()===98765?$e->getMessage():get_class($e);
 if(preg_match('/cURL error (\\d+)/',$e->getMessage(),$m)){
  $msg='cURL '.$m[1].' '.([6=>'DNS',7=>'connect',28=>'timeout',35=>'TLS handshake',60=>'certificate verification',77=>'CA bundle'][$m[1]]??'network');
 }
 echo "STOP $msg\n";exit(1);
}
PHP
)
sudo -u www-data env -i PATH=/usr/bin:/bin /usr/bin/php8.5 -d display_errors=0 -d zend.exception_ignore_args=1 -r "$code" -- "$mode" "${2:-}"
