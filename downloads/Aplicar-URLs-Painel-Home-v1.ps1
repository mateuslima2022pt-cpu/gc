$ErrorActionPreference='Stop'
$base='C:\GlobalChaseWeb';$caddy=$base+'\caddy.exe';$config=$base+'\Caddyfile-publico'
$private='C:\ProgramData\GlobalChasePanel\config.private.json'
$task='GlobalChase-Web-Publico'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
$text=[IO.File]::ReadAllText($config)
if($text.Contains('# gc-pretty-panel-v1')){throw 'Rotas amigaveis ja aplicadas. Envie esta mensagem para verificarmos.'}
$anchor='@alias path_regexp alias ^/painelglobalchase(?:/|$)'
if(!$text.Contains($anchor)){throw 'Configuracao diferente do esperado; nada alterado.'}
$rules=@'
# gc-pretty-panel-v1
  @oldLogin {
   method GET HEAD
   path_regexp oldLogin ^/GlobalChase/login\.php$
  }
  redir @oldLogin /GlobalChase/Painel 302
  @oldPlayer {
   method GET HEAD
   path_regexp oldPlayer ^/GlobalChase/jogador/dashboard\.php$
  }
  redir @oldPlayer /GlobalChase/jogador/Home 302
  @oldAdmin {
   method GET HEAD
   path_regexp oldAdmin ^/GlobalChase/admin/dashboard\.php$
  }
  redir @oldAdmin /GlobalChase/admin/Home 302
  @prettyLogin path_regexp prettyLogin ^/GlobalChase/Painel/?$
  rewrite @prettyLogin /GlobalChase/login.php
  @prettyPlayer path_regexp prettyPlayer ^/GlobalChase/jogador/Home/?$
  rewrite @prettyPlayer /GlobalChase/jogador/dashboard.php
  @prettyAdmin path_regexp prettyAdmin ^/GlobalChase/admin/Home/?$
  rewrite @prettyAdmin /GlobalChase/admin/dashboard.php
'@
$updated=$text.Replace($anchor,$rules+[Environment]::NewLine+'  '+$anchor).Replace('redir @alias /GlobalChase/login.php 302','redir @alias /GlobalChase/Painel 302')
$utf8=New-Object System.Text.UTF8Encoding($false)
$temp=$config+'.pretty-test'
[IO.File]::WriteAllText($temp,$updated,$utf8)
& $caddy validate --config $temp --adapter caddyfile
if($LASTEXITCODE -ne 0){throw 'Validacao Caddy falhou; os originais foram preservados.'}
$stamp=[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
$backup=$base+'\runtime\Caddyfile-before-pretty-'+$stamp
Copy-Item -LiteralPath $config -Destination $backup
$privateBackup='C:\ProgramData\GlobalChasePanel\config.before-pretty-'+$stamp+'.json'
Copy-Item -LiteralPath $private -Destination $privateBackup
$data=[IO.File]::ReadAllText($private)|ConvertFrom-Json
if(!$data.PSObject.Properties['links']){$data|Add-Member -NotePropertyName links -NotePropertyValue ([pscustomobject]@{})}
$data.links|Add-Member -NotePropertyName site -NotePropertyValue 'https://gblprivategames.com/' -Force
$privateUpdated=$data|ConvertTo-Json -Depth 64
$existingTask=Get-ScheduledTask -TaskName $task
if(!(@($existingTask.Actions|Where-Object{$_.Execute -eq $caddy}).Count)){throw 'Tarefa publica diferente da esperada.'}
try{
 Stop-ScheduledTask -TaskName $task
 for($i=0;$i -lt 10;$i++){
  if(!(Get-NetTCPConnection -LocalPort 443 -State Listen -ErrorAction SilentlyContinue)){break}
  Start-Sleep -Seconds 1
 }
 if(Get-NetTCPConnection -LocalPort 443 -State Listen -ErrorAction SilentlyContinue){throw 'Porta 443 ainda ocupada; nenhum outro processo foi encerrado.'}
 [IO.File]::WriteAllText($config,$updated,$utf8)
 [IO.File]::WriteAllText($private,$privateUpdated,$utf8)
 Start-ScheduledTask -TaskName $task
 $response=$null
 for($i=0;$i -lt 8;$i++){
  try{$response=Invoke-WebRequest -UseBasicParsing -Uri 'https://gblprivategames.com/painelglobalchase/' -TimeoutSec 10 -ErrorAction Stop;break}catch{Start-Sleep -Seconds 2}
 }
 if(!$response -or $response.StatusCode -ne 200 -or $response.BaseResponse.ResponseUri.AbsolutePath -ne '/GlobalChase/Painel' -or $response.Content -notmatch 'type=["'']password'){throw 'A verificacao do login amigavel falhou.'}
 if([string]$response.Headers['Set-Cookie'] -notmatch '(?i);\s*secure(?:;|$)'){throw 'A verificacao do cookie Secure falhou.'}
 Write-Host 'ROTAS AMIGAVEIS E LINK SITE ATUALIZADOS'
 Write-Host 'Login: https://gblprivategames.com/GlobalChase/Painel'
 Write-Host 'Jogador: https://gblprivategames.com/GlobalChase/jogador/Home'
 Write-Host 'Administrador: https://gblprivategames.com/GlobalChase/admin/Home'
 Write-Host 'Botao Site: https://gblprivategames.com/'
 Write-Host 'Teste entrar, navegar no painel e sair. As sessoes existentes foram mantidas.'
}catch{
 $failure=$_.Exception.Message
 Stop-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
 [IO.File]::WriteAllText($config,[IO.File]::ReadAllText($backup),$utf8)
 [IO.File]::WriteAllText($private,[IO.File]::ReadAllText($privateBackup),$utf8)
 Start-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
 throw ('Configuracoes anteriores restauradas. '+$failure)
}
