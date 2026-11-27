param([string]$Destino='C:\php')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
if (![Environment]::Is64BitOperatingSystem) { throw 'Este instalador requer Windows x64.' }
if (![Environment]::Is64BitProcess) { throw 'Abra o PowerShell de 64 bits em C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe.' }
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Abra o PowerShell como Administrador.' }
$phpExe=Join-Path $Destino 'php.exe'
if (Test-Path -LiteralPath $Destino) {
    $existing=@(Get-ChildItem -LiteralPath $Destino -Force)
    if ($existing.Count -gt 0) { throw "A pasta $Destino ja possui arquivos. Ela foi preservada. Envie esse resultado para verificarmos a instalacao existente." }
}
$odbc=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\ODBC\ODBCINST.INI\ODBC Drivers' -ErrorAction SilentlyContinue
if (!$odbc -or (!$odbc.'ODBC Driver 17 for SQL Server' -and !$odbc.'ODBC Driver 18 for SQL Server')) {
    throw 'ODBC Driver 17/18 x64 nao encontrado. A instalacao do PHP nao foi iniciada.'
}
$workDir=Join-Path $env:TEMP ('GlobalChase-PHP-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $workDir | Out-Null
function Download-Verified {
    param([string]$Url,[string]$File,[string]$Hash,[string]$Fallback='')
    try { Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $File -TimeoutSec 300 }
    catch { if (!$Fallback) { throw }; Invoke-WebRequest -UseBasicParsing -Uri $Fallback -OutFile $File -TimeoutSec 300 }
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Hash) { throw "Arquivo rejeitado: SHA256 diferente do esperado: $File" }
}
Write-Host '1/5 - Baixando PHP 8.3.37 NTS x64 do PHP.net...'
$phpZip=Join-Path $workDir 'php.zip'
Download-Verified -Url 'https://downloads.php.net/~windows/releases/php-8.3.37-nts-Win32-vs16-x64.zip' -File $phpZip -Hash '38808a798485e1c0938dfcce7e942131415fc6c7834f83a5a85a4c4edb5539d6' -Fallback 'https://downloads.php.net/~windows/releases/archives/php-8.3.37-nts-Win32-vs16-x64.zip'
Write-Host '2/5 - Baixando drivers SQL Server 5.13.3 da Microsoft...'
$sqlZip=Join-Path $workDir 'sqlsrv.zip'
Download-Verified -Url 'https://github.com/microsoft/msphpsql/releases/download/v5.13.3/Windows_5.13.3RTW.zip' -File $sqlZip -Hash '1538292e1463dc706e0c3038d685b9e55781e592b0dc8634ecf54f44eef4d4d8'
Write-Host '3/5 - Verificando Visual C++ x64...'
$runtime=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue
$runtimeOk=$false
if ($runtime -and $runtime.Installed -eq 1 -and $runtime.Version) {
    $runtimeOk=([version]$runtime.Version.TrimStart('v') -ge [version]'14.44.35211')
}
if (!$runtimeOk) {
    $vcInstaller=Join-Path $workDir 'vc_redist.x64.exe'
    Invoke-WebRequest -UseBasicParsing -Uri 'https://aka.ms/vs/17/release/vc_redist.x64.exe' -OutFile $vcInstaller -TimeoutSec 300
    $signature=Get-AuthenticodeSignature -LiteralPath $vcInstaller
    if ($signature.Status -ne 'Valid' -or !$signature.SignerCertificate -or $signature.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw 'O instalador Visual C++ nao passou na verificacao da assinatura Microsoft.' }
    $process=Start-Process -FilePath $vcInstaller -ArgumentList '/install','/quiet','/norestart' -Wait -PassThru
    if ($process.ExitCode -notin @(0,3010,1638)) { throw "Visual C++ retornou codigo $($process.ExitCode). Nenhum reinicio automatico foi solicitado." }
    if ($process.ExitCode -eq 3010) { Write-Host 'Visual C++ indicou reinicio pendente. O instalador nao reiniciara a VPS.' -ForegroundColor Yellow }
}
Write-Host '4/5 - Preparando PHP e extensoes...'
$stage=Join-Path $workDir 'php'
$sqlStage=Join-Path $workDir 'sqlsrv'
Expand-Archive -LiteralPath $phpZip -DestinationPath $stage
Expand-Archive -LiteralPath $sqlZip -DestinationPath $sqlStage
foreach ($dll in @('php_pdo_sqlsrv_83_nts_x64.dll','php_sqlsrv_83_nts_x64.dll')) {
    $matches=@(Get-ChildItem -LiteralPath $sqlStage -Recurse -File -Filter $dll)
    if ($matches.Count -ne 1) { throw "Nao foi localizada uma unica extensao compativel: $dll" }
    Copy-Item -LiteralPath $matches[0].FullName -Destination (Join-Path $stage "ext\$dll")
}
$storageRoot='C:\ProgramData\GlobalChasePanel'
New-Item -ItemType Directory -Path $storageRoot -Force | Out-Null
$acl=Get-Acl -LiteralPath $storageRoot
$acl.SetAccessRuleProtection($true,$false)
foreach ($sidValue in @('S-1-5-18','S-1-5-32-544')) {
    $sid=[Security.Principal.SecurityIdentifier]::new($sidValue)
    $rule=[Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow')
    $acl.AddAccessRule($rule)
}
Set-Acl -LiteralPath $storageRoot -AclObject $acl
$sessionDir=Join-Path $storageRoot 'sessions'
$logDir=Join-Path $storageRoot 'logs'
New-Item -ItemType Directory -Path $sessionDir,$logDir -Force | Out-Null
$extDir=(Join-Path $Destino 'ext').Replace('\','/')
$sessionIni=$sessionDir.Replace('\','/')
$errorLog=(Join-Path $logDir 'php-error.log').Replace('\','/')
$ini=@"
[PHP]
extension_dir="$extDir"
extension=php_openssl.dll
extension=php_mbstring.dll
extension=php_pdo_sqlsrv_83_nts_x64.dll
extension=php_sqlsrv_83_nts_x64.dll
date.timezone=UTC
default_charset=UTF-8
expose_php=Off
display_errors=Off
display_startup_errors=Off
log_errors=On
error_log="$errorLog"
memory_limit=128M
max_execution_time=30
post_max_size=8M
upload_max_filesize=4M
allow_url_include=Off
[Session]
session.save_path="$sessionIni"
session.use_strict_mode=1
session.use_only_cookies=1
session.cookie_httponly=1
session.cookie_samesite=Strict
"@
[IO.File]::WriteAllText((Join-Path $stage 'php.ini'),$ini,[Text.UTF8Encoding]::new($false))
if (!(Test-Path -LiteralPath $Destino)) { New-Item -ItemType Directory -Path $Destino | Out-Null }
Copy-Item -Path (Join-Path $stage '*') -Destination $Destino -Recurse
Write-Host '5/5 - Testando PHP e PDO_SQLSRV...'
& $phpExe -v
if ($LASTEXITCODE -ne 0) { throw 'PHP nao iniciou. Confira o runtime Visual C++ e envie a mensagem exibida.' }
& $phpExe -r "exit(extension_loaded('pdo_sqlsrv') && extension_loaded('sqlsrv') && in_array('sqlsrv',PDO::getAvailableDrivers(),true) ? 0 : 1);"
if ($LASTEXITCODE -ne 0) { throw "As extensoes nao carregaram. Consulte $errorLog e envie somente a mensagem do erro." }
& $phpExe --ri pdo_sqlsrv
Write-Host "PHP E PDO_SQLSRV INSTALADOS EM $Destino" -ForegroundColor Green
Write-Host 'O SQL, os componentes do jogo e as regras do firewall nao foram alterados.'
Write-Host 'Agora execute Configurar-Painel.ps1 informando -PhpPath C:\php\php.exe.'
