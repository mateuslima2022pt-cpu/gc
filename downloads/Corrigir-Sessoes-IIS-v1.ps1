$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
Import-Module WebAdministration
$site='GlobalChase-Painel-Local'
$pool='GlobalChasePainel'
$sessions='C:\ProgramData\GlobalChasePanel\sessions'
$web=Get-Website -Name $site
if(!$web -or $web.applicationPool -ne $pool){throw 'Site ou pool diferente do esperado. Nenhuma permissao alterada.'}
if(!(Test-Path -LiteralPath $sessions -PathType Container)){throw 'Pasta de sessoes nao encontrada. Configuracao preservada.'}
$beforeState=$web.State
$backup='C:\GlobalChaseWeb\runtime\sessions-acl-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'.sddl'
(Get-Acl -LiteralPath $sessions).Sddl|Set-Content -LiteralPath $backup -Encoding ASCII
$identity='IIS AppPool\'+$pool
& icacls.exe $sessions /grant ($identity+':(OI)(CI)M')|Out-Null
if($LASTEXITCODE -ne 0){throw 'Falha ao conceder gravacao de sessoes ao pool.'}
$root='C:\GlobalChasePainel-v0.2.0'
$name='gc-session-probe-'+[guid]::NewGuid().ToString('N')+'.php'
$file=Join-Path $root $name
$php=@'
<?php
ini_set('display_errors','0');
header('Content-Type: application/json');
session_name('GC_IIS_PERMISSION_PROBE');
$writable=is_writable(session_save_path() ?: sys_get_temp_dir());
$started=false;
if($writable){$started=@session_start();if($started){$_SESSION['probe']=true;session_destroy();}}
echo json_encode(['sessions_writable'=>$writable,'session_start_ok'=>$started]);
'@
$utf8=New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($file,$php,$utf8)
try{
 Start-Website -Name $site
 $check=Invoke-WebRequest -UseBasicParsing -Uri ('http://127.0.0.1:8089/'+$name) -TimeoutSec 15
 $result=$check.Content|ConvertFrom-Json
 if(!$result.sessions_writable -or !$result.session_start_ok){throw 'O PHP ainda nao conseguiu criar uma sessao. Nenhum acesso adicional foi concedido.'}
 Write-Host 'SESSOES: gravacao e criacao verificadas pelo PHP FastCGI.'
 $url='http://127.0.0.1:8089/GlobalChase/login.php'
 $login=Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 20
 if($login.StatusCode -ne 200 -or $login.Content -notmatch 'type=["'']password'){throw 'A sessao funciona, mas a tela de login ainda nao respondeu como esperado.'}
 Write-Host 'PAINEL IIS DISPONIVEL - HTTP 200'
 Write-Host ('Abra: '+$url)
 Write-Host ('Backup das permissoes: '+$backup)
 Write-Host 'O IIS local foi mantido ligado para teste. Portas 8088 e 8090, jogo e DNS preservados.'
}catch{
 if($beforeState -ne 'Started'){Stop-Website -Name $site -ErrorAction SilentlyContinue}
 throw
}finally{
 Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
}
