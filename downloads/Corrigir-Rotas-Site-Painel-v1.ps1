$ErrorActionPreference='Stop'
$base='C:\GlobalChaseWeb'
$config=Join-Path $base 'Caddyfile-teste'
$exe=Join-Path $base 'caddy.exe'
$taskName='GlobalChase-Web-Teste'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
if(!(Test-Path -LiteralPath $config) -or !(Test-Path -LiteralPath $exe)){throw 'Instalacao de teste nao encontrada.'}
$task=Get-ScheduledTask -TaskName $taskName -ErrorAction Stop
if(!(@($task.Actions|Where-Object{$_.Execute -eq $exe}).Count)){throw 'A tarefa usa outro executavel. Nenhum processo foi alterado.'}
$original=[IO.File]::ReadAllText($config)
$needle='handle /GlobalChase/* {'
if(!$original.Contains($needle)){throw 'Regra original nao encontrada. Envie o resultado para verificacao.'}
$replacement='@painel path_regexp painel ^/GlobalChase(?:/|$)'+[Environment]::NewLine+' handle @painel {'
$updated=$original.Replace($needle,$replacement)
$utf8=New-Object System.Text.UTF8Encoding($false)
$temp=Join-Path $base 'Caddyfile-correcao'
[IO.File]::WriteAllText($temp,$updated,$utf8)
& $exe validate --config $temp --adapter caddyfile
if($LASTEXITCODE -ne 0){throw 'Correcao invalida. Configuracao atual preservada.'}
$backup=$config+'.backup-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
Copy-Item -LiteralPath $config -Destination $backup
try {
 Stop-ScheduledTask -TaskName $taskName
 for($i=0;$i -lt 10;$i++){
  if(!(Get-NetTCPConnection -LocalPort 8090 -State Listen -ErrorAction SilentlyContinue)){break}
  Start-Sleep -Seconds 1
 }
 if(Get-NetTCPConnection -LocalPort 8090 -State Listen -ErrorAction SilentlyContinue){throw 'A porta 8090 continua ocupada. Nenhum processo externo foi encerrado.'}
 [IO.File]::WriteAllText($config,$updated,$utf8)
 Start-ScheduledTask -TaskName $taskName
 $site=$null
 for($i=0;$i -lt 10;$i++){
  try{$site=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8090/globalchase/' -TimeoutSec 3 -ErrorAction Stop;break}catch{Start-Sleep -Seconds 1}
 }
 if(!$site -or $site.StatusCode -ne 200 -or $site.Content -notmatch 'class="chase-nav"'){throw 'O site nao respondeu com a barra de navegacao esperada.'}
 $login=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8090/painelglobalchase/' -TimeoutSec 10 -ErrorAction Stop
 if($login.StatusCode -ne 200 -or $login.Content -notmatch 'type=["'']password'){throw 'A tela de login nao respondeu como esperado.'}
 Write-Host 'CORRECAO CONCLUIDA'
 Write-Host 'SITE: http://127.0.0.1:8090/globalchase/'
 Write-Host 'PAINEL: http://127.0.0.1:8090/painelglobalchase/'
 Write-Host 'Abra novamente o portal e pressione Ctrl+F5 antes de clicar em Explorar Grand Chase.'
 Write-Host ('Backup: '+$backup)
} catch {
 $failure=$_.Exception.Message
 Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
 Copy-Item -LiteralPath $backup -Destination $config -Force
 Start-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
 throw ('Configuracao anterior restaurada. '+$failure)
}
