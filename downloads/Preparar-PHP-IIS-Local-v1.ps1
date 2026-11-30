$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
$php='C:\php\php-cgi.exe'
$root='C:\GlobalChasePainel-v0.2.0'
$private='C:\ProgramData\GlobalChasePanel'
$site='GlobalChase-Painel-Local'
$pool='GlobalChasePainel'
if(!(Test-Path $php) -or !(Test-Path ($root+'\GlobalChase\login.php')) -or !(Test-Path ($private+'\config.private.json'))){throw 'Arquivos necessarios nao encontrados.'}
if(Get-NetTCPConnection -LocalPort 8089 -State Listen -ErrorAction SilentlyContinue){throw 'Porta 8089 ocupada. Nenhum processo foi alterado.'}
Import-Module ServerManager
$alreadyIIS=(Get-WindowsFeature Web-Server).Installed
Write-Host 'Instalando IIS e FastCGI, sem reinicializar o Windows...'
$result=Install-WindowsFeature Web-Server,Web-CGI,Web-Scripting-Tools -IncludeManagementTools
if(!$result.Success){throw 'Instalacao do IIS falhou.'}
Import-Module WebAdministration
if(!$alreadyIIS -and (Test-Path 'IIS:\Sites\Default Web Site')){Stop-Website -Name 'Default Web Site';Set-ItemProperty 'IIS:\Sites\Default Web Site' -Name serverAutoStart -Value $false}
if($result.RestartNeeded -eq 'Yes'){throw 'O Windows solicitou reinicializacao. Nao reiniciei. Envie esta mensagem para programarmos a parada do jogo.'}
if((Test-Path ('IIS:\Sites\'+$site)) -or (Test-Path ('IIS:\AppPools\'+$pool))){throw 'Site ou pool com esse nome ja existe. Configuracao preservada; envie esta mensagem.'}
& "$env:SystemRoot\System32\inetsrv\appcmd.exe" add backup ('GlobalChase-antes-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss'))
if($LASTEXITCODE -ne 0){throw 'Nao foi possivel criar backup do IIS.'}
New-WebAppPool -Name $pool|Out-Null
Set-ItemProperty ('IIS:\AppPools\'+$pool) -Name managedRuntimeVersion -Value ''
Set-ItemProperty ('IIS:\AppPools\'+$pool) -Name enable32BitAppOnWin64 -Value $false
Set-ItemProperty ('IIS:\AppPools\'+$pool) -Name processModel.identityType -Value 4
Set-ItemProperty ('IIS:\AppPools\'+$pool) -Name processModel.loadUserProfile -Value $true
$identity='IIS AppPool\'+$pool
function Grant-Access([string]$path,[string]$permission){
 & icacls.exe $path /grant ($identity+':'+$permission)|Out-Null
 if($LASTEXITCODE -ne 0){throw ('Nao foi possivel dar acesso ao pool: '+$path)}
}
Grant-Access $root '(OI)(CI)RX'
Grant-Access 'C:\php' '(OI)(CI)RX'
Grant-Access $private '(OI)(CI)RX'
Grant-Access ($private+'\config.private.json') 'R'
$storage=Join-Path $private 'storage'
New-Item -ItemType Directory -Path $storage -Force|Out-Null
Grant-Access $storage '(OI)(CI)M'
$fastcgi='system.webServer/fastCgi'
$existing=@(Get-WebConfiguration -PSPath 'MACHINE/WEBROOT/APPHOST' -Filter ($fastcgi+"/application[@fullPath='"+$php+"']"))
if(!$existing.Count){
 Add-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Filter $fastcgi -Name '.' -Value @{fullPath=$php;arguments='';instanceMaxRequests=10000;activityTimeout=120;requestTimeout=120}
 Add-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Filter ($fastcgi+"/application[@fullPath='"+$php+"']/environmentVariables") -Name '.' -Value @{name='PHP_FCGI_MAX_REQUESTS';value='10000'}
}
New-Website -Name $site -IPAddress '127.0.0.1' -Port 8089 -PhysicalPath $root -ApplicationPool $pool|Out-Null
Add-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $site -Filter 'system.webServer/handlers' -Name '.' -Value @{name='GlobalChase-PHP-FastCGI';path='*.php';verb='GET,HEAD,POST';modules='FastCgiModule';scriptProcessor=$php;resourceType='Either';requireAccess='Script'}
Set-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $site -Filter 'system.webServer/directoryBrowse' -Name enabled -Value $false
Start-Website -Name $site
$url='http://127.0.0.1:8089/GlobalChase/login.php'
try {
 $response=Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 30
 if($response.StatusCode -ne 200 -or $response.Content -notmatch 'type=["'']password'){throw 'HTML de login nao encontrado.'}
 Write-Host 'IIS E PHP FASTCGI PRONTOS'
 Write-Host ('Teste: '+$url)
 Write-Host 'O painel anterior continua em 8088. O site de teste continua em 8090.'
 Write-Host 'Nenhuma porta publica, DNS ou regra de firewall foi alterada.'
 Write-Host 'Teste login, cadastro e envio de codigo neste novo endereco antes de ativarmos HTTPS.'
} catch {
 Stop-Website -Name $site -ErrorAction SilentlyContinue
 throw ('O novo site IIS foi parado; o painel antigo foi preservado. Falha no teste: '+$_.Exception.Message)
}
