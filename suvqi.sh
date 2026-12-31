#!/usr/bin/env bash
set -euo pipefail
umask 027
exec python3 - "$0" "${1:-help}" "${2:-}" <<'BUNDLEPY'
from pathlib import Path
import sys,os,zipfile,hashlib,base64,io,subprocess,shutil,fcntl,json,tempfile,re,getpass,grp,time
script,mode,arg=sys.argv[1:]
def require(ok,msg):
 if not ok:raise SystemExit('STOP '+msg)
raw=base64.b64decode(Path(script).read_bytes().split(b'\n#PAYLOAD\n',1)[1])
require(hashlib.sha256(raw).hexdigest()=='d27fa0a259b1ec5572b0337f496188741eacf70a01cc06f92af9a49b3ecf9124','damaged bundle')
bundle=zipfile.ZipFile(io.BytesIO(raw))
require(bundle.testzip() is None,'damaged payload')
files={k[6:]:bundle.read(k) for k in bundle.namelist() if k.startswith('files/')}
expected=json.loads(bundle.read('hashes'))
migration=next(n for n in files if n.startswith('database/migrations/'))
def run(*args,**kw):return subprocess.run(args,check=True,**kw)
def www(*args,**kw):
 return run('sudo','-u','www-data','env','-i','PATH=/usr/bin:/bin','/usr/bin/php8.5',*args,cwd=new,**kw)
def artisan(*cmd):return www('artisan',*cmd,'--no-interaction')
def probe_db(phase='installed'):
 www('-r',bundle.read('probe').decode(),phase)
def lint():
 for n,data in files.items():
  if n.endswith('.blade.php'):continue
  run('/usr/bin/php8.5','-l',input=data,stdout=subprocess.DEVNULL)
def verify_files(phase):
 for n,h in expected.items():
  p=new/n
  require(not p.is_symlink() and p.resolve()==p and p.is_file(),n+' missing or symlink')
  require(hashlib.sha256(p.read_bytes()).hexdigest()==h or (n in files and p.read_bytes()==files[n]),n+' differs from a1b2dd1-production')
 for n,data in files.items():
  p=new/n
  require(p.resolve()==p and not p.is_symlink(),'unexpected symlink '+n)
  if phase=='installed' or (p.exists() and n not in expected):require(p.is_file() and p.read_bytes()==data,'unexpected version '+n)
def reset():
 artisan('route:clear')
 artisan('view:clear')
 run('sudo','systemctl','reload','php8.5-fpm')
def place(p,data):
 missing=[]
 d=p.parent
 while not d.exists(): missing.append(d);d=d.parent
 for d in reversed(missing):
  d.mkdir(mode=0o750)
  run('sudo','chgrp','www-data',str(d))
 fd,t=tempfile.mkstemp(dir=p.parent)
 try:
  with os.fdopen(fd,'wb') as f:f.write(data)
  run('sudo','chgrp','www-data',t)
  os.chmod(t,0o640)
  os.replace(t,p)
 finally:Path(t).unlink(missing_ok=True)
def install():
 verify_files('base')
 lint()
 probe_db('base')
 require(not list((new/'bootstrap/cache').glob('filament*')),'clear cached Filament components first')
 backup=new.parent/'.sadeem-trial-original'
 require(backup.resolve()==backup,'invalid backup directory')
 backup.mkdir(mode=0o700,exist_ok=True)
 require(backup.stat().st_uid==os.getuid() and not backup.stat().st_mode&0o077,'backup owner or mode')
 for n in ('routes/web.php','routes/api.php'):
  dest=backup/Path(n).name
  if not dest.exists():
   with dest.open('xb') as fh:fh.write((new/n).read_bytes())
  require(not dest.is_symlink() and hashlib.sha256(dest.read_bytes()).hexdigest()==expected[n],'original backup mismatch')
 changed=[]
 try:
  for n in sorted(files,key=lambda x:(x.startswith('routes/'),x.startswith('app/Filament/'),x)):
   p=new/n
   before=p.read_bytes() if p.exists() else None
   if before==files[n]:continue
   place(p,files[n]);changed.append((p,before))
  artisan('migrate','--force','--path='+migration)
  reset()
  probe_db()
 except BaseException:
  for p,before in reversed(changed):
   if before is None:p.unlink(missing_ok=True)
   else:place(p,before)
  print('Files reverted. Any committed trial schema and history were retained.',flush=True)
  if changed:reset()
  raise
 print('Installed. Next: configure / nginx. No changes to .env, application keys or live flags.')
settings='/etc/sadeem/qi-trial.json'
def config_write(q):
 run('sudo','install','-d','-m','0750','-o','root','-g','www-data','/etc/sadeem') if not Path('/etc/sadeem').exists() else None
 run('sudo','test','!','-L','/etc/sadeem')
 run('sudo','test','!','-L',settings)
 dst=call('sudo','mktemp','/etc/sadeem/.trial-XXXXXXXX',read=True).decode().strip()
 try:
  call('sudo','tee',dst,body=json.dumps(q).encode(),read=True)
  call('sudo','chown','root:www-data',dst)
  call('sudo','chmod','0640',dst)
  call('sudo','mv','-T',dst,settings)
 finally:call('sudo','rm','-f',dst)
def configure():
 probe_db('empty')
 pem=Path(arg).expanduser()
 require(pem.is_file() and pem.stat().st_size<=16384,'configure /path/to/qi-sandbox-public.pem')
 data=pem.read_text().strip()
 require(re.fullmatch(r'-----BEGIN PUBLIC KEY-----[A-Za-z0-9+/=\r\n]+-----END PUBLIC KEY-----',data) is not None,'Use the Qi sandbox RSA public key in PEM format only')
 run('/usr/bin/php8.5','-r',"""$k=openssl_pkey_get_public(stream_get_contents(STDIN));$d=$k?openssl_pkey_get_details($k):[];exit(($d['bits']??0)>=2048 && $d['type']===OPENSSL_KEYTYPE_RSA?0:1);""",input=data.encode())
 q={'pem':data+'\n'}
 with open('/dev/tty','r') as tty:
  for k in ['terminal','username','password']:
   v=getpass.getpass('QiCard SANDBOX '+k+' (hidden): ')
   require(v.strip() and not re.search(r'[\x00-\x1f\x7f]',v),'invalid '+k)
   q[k]=v
  print('Approved whole IQD test amount: ',end='',flush=True)
  q['amount']=tty.readline().strip()
  require(re.fullmatch('[1-9][0-9]{0,11}',q['amount']),'invalid amount')
  print('Type SANDBOX to confirm test credentials only and allow manual sandbox actions: ',end='',flush=True)
  require(tty.readline().strip()=='SANDBOX','cancelled')
 q['enabled']=True
 config_write(q)
 try:probe_db('armed')
 except BaseException:
  q['enabled']=False;config_write(q);raise
def disable():
 require(call('sudo','test','-f',settings) is None,'no settings')
 q=json.loads(call('sudo','cat',settings,read=True))
 q['enabled']=False
 config_write(q)
 print('Manual trial calls disabled. History retained. QI_LIVE unchanged.')
import re,fcntl,time,signal
base=Path('/var/www/pay.al-sadeem.com/releases')
old=base/'a1b2dd1'
new=base/'a1b2dd1-production'
host='pay.al-sadeem.com'
ip='10.10.10.3'
tag='sadeem-managed-production-root'
def call(*args,read=False,body=None):
 return subprocess.run(args,input=body,stdout=subprocess.PIPE if read else None,check=True,timeout=60).stdout
def preflight():
 require(new.is_dir() and new.resolve()==new and (new/'.env').is_file(),'prepare production first')
 for f in ['public/index.php','.env','vendor/autoload.php']:
  call('sudo','-u','www-data','test','-r',str(new/f))
 for f in ['storage/framework/views','storage/logs','storage/framework/sessions','bootstrap/cache']:
  call('sudo','-u','www-data','test','-w',str(new/f))
 probe_db()
 call('sudo','systemctl','is-active','--quiet','php8.5-fpm.service','sadeem-production-queue.service','sadeem-production-scheduler.service')
def probe(prod):
 root=(new if prod else old)/'public'
 token=secrets.token_hex(24)
 require(root.resolve()==root and os.access(root,os.W_OK),'release public directory is not writable by deployment user')
 marker=root/('release-check-'+secrets.token_hex(16)+'.txt')
 with marker.open('x') as f:f.write(token)
 try:
  marker.chmod(0o644)
  return probe_http(marker.name,token,prod)
 finally:marker.unlink(missing_ok=True)
def probe_http(name,token,prod):
 for i in range(5):
  try:
   result=call('curl','--noproxy','*','-fsS','--max-time','5','-H','Host: '+host,'http://'+ip+':8006/'+name,read=True)
   if result!=token.encode():
    time.sleep(1)
    continue
   for path in ['/up','/admin/login']+(['/qi-trial/finish'] if prod else []):
    headers=call('curl','--noproxy','*','-sS','--max-time','6','-H','Host: '+host,'-D','-','-o','/dev/null','http://'+ip+':8006'+path,read=True).decode('latin1')
    if not re.match(r'HTTP/\S+ 200\b',headers):break
   else:return
  except subprocess.CalledProcessError: pass
  time.sleep(1)
 raise RuntimeError('Origin health, release header or admin login check failed')
def reload_site():
 call('sudo','nginx','-t')
 call('sudo','systemctl','reload','nginx')
def transform(data,reverse):
 a,b=(new,old) if reverse else (old,new)
 require(len(re.findall(rb'(?m)^\s*server\s*\{',data))==1 and len(re.findall(rb'(?m)^\s*root\s+',data))==1,'requires one dedicated server and root')
 require(re.search(rb'(?m)^\s*fastcgi_param\s+SCRIPT_FILENAME\s+\$document_root/index\.php;',data) and re.search(rb'(?m)^\s*fastcgi_pass\s+unix:/run/php/php8\.5-fpm\.sock;',data),'unexpected FastCGI setup')
 require(not re.search(rb'(?m)^\s*fastcgi_param\s+APP_ENV\b',data),'FPM environment override')
 line=b'    # sadeem-managed-production-root\n'
 if reverse:
  require(data.count(line)==1,'no managed production header')
  data=data.replace(line,b'')
 else:require(tag.lower().encode() not in data.lower(),'unexpected release marker')
 rule=rb'(?m)^([ \t]*root[ \t]+)'+re.escape(str(a/'public').encode())+rb'([ \t]*;[ \t]*\n)'
 data,n=re.subn(rule,lambda m:m[1]+str(b/'public').encode()+m[2]+(b'' if reverse else line),data)
 require(n==1,'unexpected root or release already selected')
 return data
def write_site(site,before,after):
 require(call('sudo','cat',str(site),read=True)==before,'configuration changed concurrently')
 temp=call('sudo','mktemp',str(site)+'.tmp.XXXXXXXX',read=True).decode().strip()
 try:
  call('sudo','cp','-p',str(site),temp)
  call('sudo','tee',temp,body=after,read=True)
  call('sudo','mv','-T',temp,str(site))
 finally:call('sudo','rm','-f',temp)
def change(site,current,replacement,reverse):
 backup=str(site)+'.bak.'+str(time.time_ns())
 call('sudo','cp','-p',str(site),backup)
 print('Backup:',backup,flush=True)
 try:
  write_site(site,current,replacement)
  reload_site()
  probe(not reverse)
 except BaseException:
  print('Switch failed. Checking restore.',flush=True)
  if call('sudo','cat',str(site),read=True)==replacement:
   write_site(site,replacement,current)
   reload_site()
   probe(reverse)
   print('Previous configuration restored and checked.')
  raise
def route(mode):
 require(os.geteuid()!=0,'run as sadeem, not root')
 call('sudo','-v')
 lock=os.open(base,os.O_RDONLY|os.O_DIRECTORY)
 fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
 reverse=mode=='rollback-nginx'
 if not reverse:preflight()
 dump=call('sudo','nginx','-T',read=True)
 matches=[]
 for chunk in dump.split(b'# configuration file ')[1:]:
  name,_,data=chunk.partition(b':\n')
  if re.search(rb'(?m)^\s*server_name\s+pay\.al-sadeem\.com\s*;',data) and re.search(rb'(?m)^\s*listen\s+10\.10\.10\.3:8006\s*;',data):
   matches.append(Path(os.fsdecode(name)))
 require(len(matches)==1,'expected one dedicated pay.al-sadeem.com origin on 10.10.10.3:8006')
 site=matches[0].resolve(strict=True)
 require(site.parent in [Path('/etc/nginx/conf.d'),Path('/etc/nginx/sites-available'),Path('/etc/nginx/sites-enabled')] and site.is_file() and site.stat().st_uid==0 and not site.stat().st_mode&0o022,'unexpected Nginx file owner, permissions or path')
 data=call('sudo','cat',str(site),read=True)
 if not reverse and tag.encode() in data and str(new/'public').encode() in data:
  probe(True)
  print('Already switched. PASS origin checks.')
  return
 replacement=transform(data,reverse)
 for release in (old,new):
  require((release/'public').resolve()==release/'public' and os.access(release/'public',os.W_OK),'check public directory ownership')
 if not reverse:probe(False)
 print('Validated',site,flush=True)
 if mode=='check-nginx':return
 change(site,data,replacement,reverse)
 print('PASS Nginx and origin checks:',old if reverse else new)
if mode in ['help','guide','verify']:
 print('PASS bundle SHA256 and ZIP integrity')
 if mode!='verify':
  print("""على VM Laravel بحساب sadeem فقط. احتفظ بنسخة احتياطية من قاعدة البيانات قبل الترحيل.
apply  تثبيت الوحدة وإضافة جدولين تجريبيين فقط. لا يبدّل Nginx.
check  فحص حالة التثبيت
configure /path/to/qi-sandbox-public.pem  إعداد بيانات Sandbox يدوياً من الطرفية. لا تستخدم مفتاح PostgreSQL ولا أي مفتاح خاص.
nginx  تحويل الموقع إلى الإصدار الجديد بوضع QI_LIVE=false فقط مع فحص واسترجاع عند الفشل
rollback-nginx  إعادة توجيه الموقع السابق. لا تحذف البيانات. تأكد أولاً من عدم وجود إشعارات معلقة.
disable  تعطيل الاتصال التجريبي بعد انتهاء الاختبار. لا يفعّل الإنتاج.
افتح https://pay.al-sadeem.com/admin/qi-merchant-sandbox وسجّل الدخول بحساب الإنتاج وفعّل MFA.
الدفع والاسترداد يتطلبان دفعتين منفصلتين عبر صفحة المزود ببطاقات اختبار فقط ثم الاستعلام ووصول إشعار موقع.
للإلغاء أنشئ دفعة ثالثة واستعلم عنها قبل فتح بوابة الدفع. اطلب الإلغاء. يحتاج تأكيد الإلغاء والاسترداد إلى مستخدم آخر مخوّل.
لا تعِد إرسال أي حالة مجهولة. راجع المعرفات لدى QiCard. نزّل التقرير بعد اكتمال الثلاث. لا يتم إرسال التقرير تلقائياً.
بعد موافقة المزود استخدم disable وأكمل إعدادات مزود الإنتاج المستقلة وفحوصه قبل السماح بأي عملية حقيقية.""")
 sys.exit()
require(mode in ['apply','check','configure','nginx','check-nginx','rollback-nginx','disable'],'use guide')
require(os.geteuid()!=0,'run as sadeem without sudo')
require(new.is_dir() and new.resolve()==new and new.stat().st_uid==os.getuid(),'wrong owner or release')
lockfd=os.open(new,os.O_RDONLY|os.O_DIRECTORY)
fcntl.flock(lockfd,fcntl.LOCK_EX|fcntl.LOCK_NB)
call('sudo','-v')
try:
 if mode=='apply':install()
 elif mode=='disable':disable()
 elif mode=='rollback-nginx':route(mode)
 else:
  verify_files('installed')
  if mode=='configure':configure()
  elif mode=='check':probe_db()
  else:route(mode)
except subprocess.CalledProcessError as e:
 raise SystemExit('STOP command failed, exit '+str(e.returncode)+' ('+str(e.cmd[0])+')')
except Exception as e:raise SystemExit('STOP '+str(e))
BUNDLEPY
#PAYLOAD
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
MDFfcWlfdHJpYWwucGhwUEsBAhQDFAAAAAgA9WKfXRgmkdLABQAAOA4AAC4AAAAAAAAAAAAAAKSB
TQgAAGZpbGVzL2FwcC9GaWxhbWVudC9QYWdlcy9RaU1lcmNoYW50U2FuZGJveC5waHBQSwECFAMU
AAAACAD1Yp9dloxEF/UNAAA7LwAAOAAAAAAAAAAAAAAApIFZDgAAZmlsZXMvYXBwL01vZHVsZXMv
UHJvdmlkZXJzL0FjY2VwdGFuY2UvTWVyY2hhbnRUcmlhbC5waHBQSwECFAMUAAAACACWYp9doHux
RHwFAACuDAAAMgAAAAAAAAAAAAAApIGkHAAAZmlsZXMvYXBwL01vZHVsZXMvUHJvdmlkZXJzL0Fj
Y2VwdGFuY2UvR2F0ZXdheS5waHBQSwECFAMUAAAACAD1Yp9dV7eQh1gHAABsDwAAMwAAAAAAAAAA
AAAApIFwIgAAZmlsZXMvcmVzb3VyY2VzL3ZpZXdzL3FpLW1lcmNoYW50LXNhbmRib3guYmxhZGUu
cGhwUEsBAhQDFAAAAAgA9WKfXY3TFpmeAQAAsQIAAAYAAAAAAAAAAAAAAIABGSoAAGhhc2hlc1BL
AQIUAxQAAAAIAPVin10ANrFiBwUAAIwKAAAFAAAAAAAAAAAAAACkgdsrAABwcm9iZVBLBQYAAAAA
CQAJANQCAAAFMQAAAAA=
