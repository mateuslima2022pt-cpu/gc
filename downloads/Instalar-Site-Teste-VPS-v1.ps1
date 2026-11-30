param([string]$Pacote='')
$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
if(!$Pacote){
  foreach($candidate in @((Join-Path ([Environment]::GetFolderPath('Desktop')) 'GlobalChase-Site-v1.zip'),(Join-Path $env:USERPROFILE 'Downloads\GlobalChase-Site-v1.zip'))){
    if(Test-Path -LiteralPath $candidate){$Pacote=$candidate;break}
  }
}
if(!$Pacote){$Pacote=Read-Host 'Cole o caminho completo do GlobalChase-Site-v1.zip copiado para a VPS'}
$Pacote=$Pacote.Trim('"')
if(!(Test-Path -LiteralPath $Pacote -PathType Leaf)){throw 'Pacote ZIP nao encontrado.'}
if((Get-FileHash -LiteralPath $Pacote -Algorithm SHA256).Hash -ne '8be91f65c5e2889c4a4b67d132cbebb585caf7a8b5b781547459e6e17ec5f590'){throw 'Hash do pacote incorreto. Use o ZIP enviado junto deste instalador.'}
if(Get-NetTCPConnection -LocalPort 8090 -State Listen -ErrorAction SilentlyContinue){throw 'Porta local 8090 ocupada. Nenhum processo foi encerrado.'}
$base='C:\GlobalChaseWeb'
if(Test-Path -LiteralPath $base){throw 'C:\GlobalChaseWeb ja existe. Pasta preservada; envie esta mensagem para continuarmos.'}
if(!(Test-Path 'C:\GlobalChasePainel-v0.2.0\GlobalChase\login.php')){throw 'Painel existente nao encontrado.'}
$null=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8088/GlobalChase/login.php' -TimeoutSec 10
$stage=Join-Path $env:TEMP ('gc-web-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage|Out-Null
Expand-Archive -LiteralPath $Pacote -DestinationPath (Join-Path $stage 'site')
foreach($file in @('index.html','globalchase\index.html','app.js','assets\cazeaje-world.png')){
 if(!(Test-Path -LiteralPath (Join-Path $stage ('site\'+$file)))){throw ('Arquivo ausente: '+$file)}
}
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$zip=Join-Path $stage 'caddy.zip'
Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/caddyserver/caddy/releases/download/v2.10.2/caddy_2.10.2_windows_amd64.zip' -OutFile $zip
if((Get-FileHash -LiteralPath $zip -Algorithm SHA512).Hash -ne '88347875f0cd4b5e26bb39cd1f359613f932d54158d560e03244004d1ba6e61aae0cd625ba7c913bd46df096ef973fef2249396b0bb81143414378cb4447aeb8'){throw 'Verificacao do Caddy falhou.'}
Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $stage 'caddy')
New-Item -ItemType Directory -Path $base|Out-Null
Move-Item -LiteralPath (Join-Path $stage 'site') -Destination (Join-Path $base 'site')
New-Item -ItemType Directory -Path (Join-Path $base 'runtime')|Out-Null
Copy-Item -LiteralPath (Join-Path $stage 'caddy\caddy.exe') -Destination (Join-Path $base 'caddy.exe')
$config=@'
{
 admin off
 auto_https off
}
http://127.0.0.1:8090 {
 bind 127.0.0.1
 @blocked path /GlobalChase/includes/* /GlobalChase/config.php /GlobalChase/vendor/* /GlobalChase/storage/* /.git/*
 handle @blocked {
  respond 404
 }
 handle /painelglobalchase/* {
  redir /GlobalChase/login.php 302
 }
 handle /GlobalChase/* {
  reverse_proxy 127.0.0.1:8088
 }
 handle {
  root * C:/GlobalChaseWeb/site
  file_server
 }
 log {
  output file C:/GlobalChaseWeb/runtime/acesso.json {
   roll_size 10MiB
   roll_keep 3
  }
 }
}
'@
$utf8=New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText((Join-Path $base 'Caddyfile-teste'),$config,$utf8)
& (Join-Path $base 'caddy.exe') validate --config (Join-Path $base 'Caddyfile-teste') --adapter caddyfile
if($LASTEXITCODE -ne 0){throw 'Configuracao de teste invalida.'}
$taskName='GlobalChase-Web-Teste'
if(Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue){throw 'Tarefa de teste ja existe e foi preservada.'}
$action=New-ScheduledTaskAction -Execute (Join-Path $base 'caddy.exe') -Argument 'run --config C:\GlobalChaseWeb\Caddyfile-teste --adapter caddyfile' -WorkingDirectory $base
$trigger=New-ScheduledTaskTrigger -AtStartup
$settings=New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -User SYSTEM -RunLevel Highest|Out-Null
Start-ScheduledTask -TaskName $taskName
$ready=$false
for($attempt=0;$attempt -lt 10;$attempt++){
 try{$r=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8090/globalchase/' -TimeoutSec 3;if($r.StatusCode -eq 200){$ready=$true;break}}catch{}
 Start-Sleep -Seconds 1
}
if(!$ready){throw 'O site nao respondeu; envie a mensagem de erro e consulte a tarefa GlobalChase-Web-Teste.'}
foreach($url in @('http://127.0.0.1:8090/','http://127.0.0.1:8090/globalchase/','http://127.0.0.1:8090/painelglobalchase/')){
 $r=Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 10
 Write-Host ('OK '+$r.StatusCode+' '+$url)
}
Write-Host 'TESTE LOCAL PRONTO. Abra http://127.0.0.1:8090/ no navegador da VPS.'
Write-Host 'Servidor do jogo e painel existente preservados. DNS e firewall nao foram alterados.'
Write-Host 'Ainda nao publicado na internet. A proxima etapa e preparar PHP de producao e HTTPS.'
