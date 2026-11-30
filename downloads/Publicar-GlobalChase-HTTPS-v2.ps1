param([switch]$Ativar)
$ErrorActionPreference='Stop'
$base='C:\GlobalChaseWeb';$exe=$base+'\caddy.exe';$config=$base+'\Caddyfile-publico'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
$null=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8089/GlobalChase/login.php' -TimeoutSec 20
$utf8=New-Object System.Text.UTF8Encoding($false)
$storage='C:\ProgramData\GlobalChaseWeb\caddy'
New-Item -ItemType Directory -Path $storage -Force|Out-Null
& icacls.exe 'C:\ProgramData\GlobalChaseWeb' /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F'|Out-Null
if($LASTEXITCODE -ne 0){throw 'Falha ao proteger os certificados.'}
$caddy=@'
{
 admin off
 storage file_system {
  root C:/ProgramData/GlobalChaseWeb/caddy
 }
}
gblprivategames.com {
 encode gzip
 route {
  @blocked path_regexp blocked (?i)^/(?:GlobalChase|painelglobalchase)/(?:includes|vendor|storage|config\.php)(?:/|$)
  respond @blocked 404
  @alias path_regexp alias ^/painelglobalchase(?:/|$)
  redir @alias /GlobalChase/login.php 302
  @panel path_regexp panel ^/GlobalChase(?:/|$)
  reverse_proxy @panel 127.0.0.1:8089 {
   header_up X-Forwarded-Proto {scheme}
   header_up X-Real-IP {remote_host}
  }
  root * C:/GlobalChaseWeb/site
  file_server
 }
 header X-Content-Type-Options nosniff
 log {
  output file C:/GlobalChaseWeb/runtime/publico-acesso.json {
   roll_size 10MiB
   roll_keep 3
  }
 }
}
www.gblprivategames.com {
 redir https://gblprivategames.com{uri} permanent
}
'@
[IO.File]::WriteAllText($config,$caddy,$utf8)
& $exe validate --config $config --adapter caddyfile
if($LASTEXITCODE -ne 0){throw 'Configuracao publica invalida.'}
if(!$Ativar){
 Write-Host 'CONFIGURACAO HTTPS PREPARADA. Nenhuma porta publica foi aberta.'
 Write-Host 'Agora substitua o ALIAS/A da raiz no Porkbun por A -> 38.247.150.25.'
 Write-Host 'Mantenha www CNAME -> gblprivategames.com e os registros Brevo.'
 Write-Host 'Depois execute novamente este script com -Ativar.'
 exit 0
}
$addresses=@(Resolve-DnsName 'gblprivategames.com' -Type A -Server '1.1.1.1' -DnsOnly -ErrorAction Stop|Where-Object IPAddress|Select-Object -ExpandProperty IPAddress)
if(!$addresses.Count -or @($addresses|Where-Object{$_ -ne '38.247.150.25'}).Count){throw ('DNS ainda nao aponta exclusivamente para a VPS: '+($addresses -join ', '))}
$ipv6=@(Resolve-DnsName 'gblprivategames.com' -Type AAAA -Server '1.1.1.1' -DnsOnly -ErrorAction SilentlyContinue|Where-Object IPAddress)
if($ipv6.Count){throw 'Existe registro AAAA. Precisamos conferir o IPv6 antes de ativar.'}
foreach($port in @(80,443)){if(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue){throw ('Porta ocupada: '+$port+'. Nenhum processo foi encerrado.')}}
$backup=Join-Path $base ('runtime\https-backup-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $backup|Out-Null
$panel='C:\GlobalChasePainel-v0.2.0\GlobalChase'
$bootstrap=Join-Path $panel 'includes\bootstrap.php';$auth=Join-Path $panel 'includes\auth.php'
$proxy=@'
/* gc-trusted-proxy-v1 */
$gcProxyHost = strtolower(explode(':', $_SERVER['HTTP_HOST'] ?? '')[0]);
if (in_array($_SERVER['REMOTE_ADDR'] ?? '', ['127.0.0.1','::1'], true)
    && in_array($gcProxyHost, ['gblprivategames.com','www.gblprivategames.com'], true)
    && ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https'
    && filter_var($_SERVER['HTTP_X_REAL_IP'] ?? '', FILTER_VALIDATE_IP)) {
    $_SERVER['HTTPS'] = 'on';
    $_SERVER['GC_VERIFIED_CLIENT_IP'] = $_SERVER['HTTP_X_REAL_IP'];
}
'@
$bootText=[IO.File]::ReadAllText($bootstrap);$authText=[IO.File]::ReadAllText($auth)
if(!$bootText.Contains('gc-trusted-proxy-v1')){
 $decl=[regex]::Match($bootText,'declare\s*\(\s*strict_types\s*=\s*1\s*\)\s*;')
 if(!$decl.Success){throw 'Bootstrap diferente do esperado. Arquivo preservado.'}
 $bootText=$bootText.Insert($decl.Index+$decl.Length,[Environment]::NewLine+$proxy+[Environment]::NewLine)
}
$sessionMarker="session_name("+ '$c['+"'session_name'"+"])"
if(!$authText.Contains('GC_VERIFIED_CLIENT_IP')){
 if(!$authText.Contains($sessionMarker)){throw 'Inicializacao de sessao diferente do esperado.'}
 $insert="if (isset("+ '$_SERVER['+"'GC_VERIFIED_CLIENT_IP'"+"])) { "+ '$_SERVER['+"'REMOTE_ADDR'"+"] = "+ '$_SERVER['+"'GC_VERIFIED_CLIENT_IP'"+"]; } "
 $authText=$authText.Replace($sessionMarker,$insert+$sessionMarker)
}
foreach($entry in @(@{path=$bootstrap;text=$bootText},@{path=$auth;text=$authText})){
 $temp=$entry.path+'.https-test.php'
 [IO.File]::WriteAllText($temp,$entry.text,$utf8)
 & 'C:\php\php.exe' -l $temp
 Remove-Item -LiteralPath $temp -Force
 if($LASTEXITCODE -ne 0){throw 'Validacao PHP falhou; os originais foram preservados.'}
 Copy-Item -LiteralPath $entry.path -Destination (Join-Path $backup ([IO.Path]::GetFileName($entry.path)))
}
[IO.File]::WriteAllText($bootstrap,$bootText,$utf8);[IO.File]::WriteAllText($auth,$authText,$utf8)

# Restore domain-relative public links changed during the local login test.
foreach($webName in @('index.html','company.js')){
 $webPath=Join-Path ($base+'\site') $webName
 Copy-Item -LiteralPath $webPath -Destination (Join-Path $backup ('site-'+$webName))
 $webText=[IO.File]::ReadAllText($webPath).Replace('http://127.0.0.1:8088/GlobalChase/login.php','/painelglobalchase/')
 [IO.File]::WriteAllText($webPath,$webText,$utf8)
}

foreach($port in @(80,443)){
 $rule='GlobalChase-Web-TCP-'+$port
 if(!(Get-NetFirewallRule -Name $rule -ErrorAction SilentlyContinue)){New-NetFirewallRule -Name $rule -DisplayName $rule -Direction Inbound -Action Allow -Protocol TCP -LocalPort $port|Out-Null}
}
$task='GlobalChase-Web-Publico'
if(Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue){throw 'Tarefa publica ja existe; configuracao preservada para verificacao.'}
$action=New-ScheduledTaskAction -Execute $exe -Argument 'run --config C:\GlobalChaseWeb\Caddyfile-publico --adapter caddyfile' -WorkingDirectory $base
$trigger=New-ScheduledTaskTrigger -AtStartup
$settings=New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger -Settings $settings -User SYSTEM -RunLevel Highest|Out-Null
Start-ScheduledTask -TaskName $task
Write-Host 'SERVIDOR PUBLICO INICIADO. O Caddy solicitara os certificados automaticamente.'
Write-Host 'Aguarde a emissao e abra https://gblprivategames.com/'
Write-Host 'Teste portal, site e login pelo dominio. Envie qualquer erro antes de seguir com pagamentos.'
Write-Host ('Backup PHP: '+$backup)
