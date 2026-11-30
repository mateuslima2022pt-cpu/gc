$ErrorActionPreference='Stop'
Import-Module WebAdministration
$site='GlobalChase-Painel-Local'
$root='C:\GlobalChasePainel-v0.2.0'
$state=(Get-Website -Name $site).State
$name='gc-iis-check-'+[guid]::NewGuid().ToString('N')+'.php'
$file=Join-Path $root $name
$php=@'
<?php
ini_set('display_errors','0');
header('Content-Type: application/json');
echo json_encode([
'php'=>PHP_VERSION,'sapi'=>PHP_SAPI,'ini'=>php_ini_loaded_file(),
'pdo_sqlsrv'=>extension_loaded('pdo_sqlsrv'),'sqlsrv'=>extension_loaded('sqlsrv'),
'openssl'=>extension_loaded('openssl'),'mbstring'=>extension_loaded('mbstring'),
'config_readable'=>is_readable('C:/ProgramData/GlobalChasePanel/config.private.json'),
'storage_writable'=>is_writable('C:/ProgramData/GlobalChasePanel/storage'),
'session_path'=>session_save_path(),
'session_path_writable'=>is_writable(session_save_path() ?: sys_get_temp_dir())
],JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES);
'@
$utf8=New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($file,$php,$utf8)
try{
 Start-Website -Name $site
 $anon=Get-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $site -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name userName
 Write-Host ('Identidade anonima IIS: '+$anon.Value)
 $testPaths = @(("/" + $name), '/GlobalChase/login.php')
 foreach($path in $testPaths){
  $uri='http://127.0.0.1:8089'+$path
  Write-Host ('TESTE '+$path)
  try{
   $r=Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 20 -ErrorAction Stop
   Write-Host ('HTTP '+$r.StatusCode)
   if($path -eq ('/' + $name)){Write-Host $r.Content}
  }catch{
   $response=$_.Exception.Response
   if($response){
    Write-Host ('HTTP '+[int]$response.StatusCode)
    $reader=New-Object IO.StreamReader($response.GetResponseStream())
    try{$body=$reader.ReadToEnd()}finally{$reader.Dispose()}
    foreach($label in @('Module','Notification','Handler','Error Code','Config Error','Config File')){
     $pattern='(?is)<th[^>]*>\s*'+[regex]::Escape($label)+'\s*</th>\s*<td[^>]*>(.*?)</td>'
     $match=[regex]::Match($body,$pattern)
     if($match.Success){$value=[Net.WebUtility]::HtmlDecode([regex]::Replace($match.Groups[1].Value,'<[^>]+>',' '));Write-Host ($label+': '+$value.Trim())}
    }
    $code=[regex]::Match($body,'(?i)0x[0-9a-f]{8}')
    if($code.Success){Write-Host ('Codigo encontrado: '+$code.Value)}
   }else{Write-Host $_.Exception.Message}
  }
 }
}finally{
 Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
 if($state -ne 'Started'){Stop-Website -Name $site -ErrorAction SilentlyContinue}
}
$web=Get-Website -Name $site
$logDir=[Environment]::ExpandEnvironmentVariables([string]$web.logFile.directory)
$logPath=Join-Path $logDir ('W3SVC'+$web.Id)
$last=Get-ChildItem -LiteralPath $logPath -Filter '*.log' -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending|Select-Object -First 1
if($last){
 Write-Host 'IIS LOG - formato e ultimas requisicoes de login/diagnostico'
 $lines=Get-Content -LiteralPath $last.FullName
 $lines|Where-Object{$_ -like '#Fields:*'}|Select-Object -Last 1|ForEach-Object{Write-Host $_}
 $lines|Where-Object{$_ -match '/GlobalChase/login.php|gc-iis-check-'}|Select-Object -Last 6|ForEach-Object{Write-Host $_}
}
Write-Host 'FIM. Nenhuma senha ou valor da configuracao privada foi lido. O estado anterior do novo site IIS foi restaurado.'

