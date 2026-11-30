$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
$ini='C:\php\php.ini';$php='C:\php\php.exe';$dll='C:\php\ext\php_curl.dll'
if(!(Test-Path -LiteralPath $dll)){throw 'php_curl.dll nao encontrada em C:\php\ext. Nao baixe DLLs avulsas; envie esta mensagem.'}
Import-Module WebAdministration
$pool='GlobalChasePainel'
if(!(Test-Path ('IIS:\AppPools\'+$pool))){throw 'Pool IIS esperado nao encontrado.'}
$original=[IO.File]::ReadAllText($ini)
$active='(?im)^\s*extension\s*=\s*["'']?(?:php_)?curl(?:\.dll)?["'']?\s*(?:;[^\r\n]*)?$'
$commented='(?im)^\s*;\s*extension\s*=\s*["'']?(?:php_)?curl(?:\.dll)?["'']?\s*(?:;[^\r\n]*)?$'
if([regex]::IsMatch($original,$active)){$updated=$original}
elseif([regex]::IsMatch($original,$commented)){$updated=[regex]::Replace($original,$commented,'extension=curl')}
else{$updated=$original+[Environment]::NewLine+'extension=curl'+[Environment]::NewLine}
$utf8=New-Object System.Text.UTF8Encoding($false)
$temp=$ini+'.curl-check.ini';$probeCli='C:\php\gc-curl-check-'+[guid]::NewGuid().ToString('N')+'.php'
try{
 [IO.File]::WriteAllText($temp,$updated,$utf8)
 [IO.File]::WriteAllText($probeCli,"<?php exit(extension_loaded('curl') ? 0 : 1);",$utf8)
 & $php -c $temp $probeCli
 if($LASTEXITCODE -ne 0){throw 'PHP nao carregou cURL no teste. Original preservado; envie o erro exibido acima.'}
}finally{
 Remove-Item -LiteralPath $temp,$probeCli -Force -ErrorAction SilentlyContinue
}
$backup='C:\GlobalChaseWeb\runtime\php-before-curl-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'.ini'
Copy-Item -LiteralPath $ini -Destination $backup
$probeName='curl-iis-check-'+[guid]::NewGuid().ToString('N')+'.php'
$probe='C:\GlobalChasePainel-v0.2.0\'+$probeName
$health=@'
<?php
ini_set('display_errors','0');
header('Content-Type: application/json');
$result=['curl'=>extension_loaded('curl'),'stripe_tls'=>false,'paypal_tls'=>false];
if($result['curl']){
 foreach(['stripe_tls'=>'https://api.stripe.com/','paypal_tls'=>'https://api-m.sandbox.paypal.com/'] as $name=>$url){
  $ch=curl_init($url);
  curl_setopt_array($ch,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_NOBODY=>true,CURLOPT_CONNECTTIMEOUT=>8,CURLOPT_TIMEOUT=>15,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_SSL_VERIFYPEER=>true,CURLOPT_SSL_VERIFYHOST=>2,CURLOPT_CAINFO=>'C:/ProgramData/GlobalChasePanel/payments/cacert.pem']);
  $response=curl_exec($ch);
  $result[$name]=$response!==false&&curl_errno($ch)===0&&curl_getinfo($ch,CURLINFO_RESPONSE_CODE)>0;
  curl_close($ch);
 }
}
echo json_encode($result);
'@
try{
 [IO.File]::WriteAllText($ini,$updated,$utf8)
 [IO.File]::WriteAllText($probe,$health,$utf8)
 Restart-WebAppPool -Name $pool
 $check=Invoke-WebRequest -UseBasicParsing -Uri ('http://127.0.0.1:8089/'+$probeName) -TimeoutSec 45
 $result=$check.Content|ConvertFrom-Json
 if(!$result.curl){throw 'IIS ainda nao carregou cURL.'}
 Write-Host ('PHP IIS: '+$check.Content)
 if(!$result.stripe_tls -or !$result.paypal_tls){throw 'cURL carregou, mas o teste TLS com os provedores falhou. Confira o resultado acima.'}
 $login=Invoke-WebRequest -UseBasicParsing -Uri 'https://gblprivategames.com/GlobalChase/Painel' -TimeoutSec 20
 if($login.StatusCode -ne 200){throw 'Teste de disponibilidade do login falhou.'}
 Write-Host 'CURL HABILITADO NO IIS. CONEXOES TLS COM STRIPE E PAYPAL VALIDADAS.'
 Write-Host ('Backup: '+$backup)
 Write-Host 'Execute novamente Instalar-Webhooks-Teste.ps1. O jogo nao foi reiniciado.'
}catch{
 $failure=$_.Exception.Message
 [IO.File]::WriteAllText($ini,$original,$utf8)
 Restart-WebAppPool -Name $pool -ErrorAction SilentlyContinue
 throw ('php.ini anterior restaurado. '+$failure)
}finally{Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue}
