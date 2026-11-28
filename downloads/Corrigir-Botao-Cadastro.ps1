param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$target=Join-Path $Painel 'GlobalChase\auth\register.php'
if (!(Test-Path -LiteralPath $target) -or !(Test-Path -LiteralPath $PhpPath)) { throw 'Confira o caminho do cadastro e do PHP.' }
$content=[IO.File]::ReadAllText($target)
if (!$content.Contains('id="registerForm"') -or !$content.Contains('</style>')) { throw 'Formulario de cadastro nao reconhecido. Nenhum arquivo alterado.' }
$pattern='(<button\b[^>]*class="[^"]*old-login-button[^"]*"[^>]*>)[^<]*(</button>)'
if (![regex]::IsMatch($content,$pattern)) { throw 'Botao de cadastro nao encontrado. Nenhum arquivo alterado.' }
$content=[regex]::Replace($content,$pattern,'${1}CADASTRAR${2}')
if (!$content.Contains('gc-register-label-fix')) {
 $css=@'
/* gc-register-label-fix: show the real registration button label. */
#registerForm .old-login-button{font-size:15px !important}
#registerForm .old-login-button::before,#registerForm .old-login-button::after{content:none !important;display:none !important}
'@
 $content=$content.Replace('</style>',($css+"`r`n</style>"))
}
$temp=Join-Path (Split-Path -Parent $target) ('register-check-'+[guid]::NewGuid().ToString('N')+'.php')
try {
 [IO.File]::WriteAllText($temp,$content,[Text.UTF8Encoding]::new($false))
 & $PhpPath -l $temp
 if ($LASTEXITCODE -ne 0) { throw 'Validacao PHP falhou. Cadastro original preservado.' }
 $backupDir=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('cadastro-botao-'+[guid]::NewGuid().ToString('N'))
 New-Item -ItemType Directory -Path $backupDir | Out-Null
 Copy-Item -LiteralPath $target -Destination (Join-Path $backupDir 'register.php')
 [IO.File]::Replace($temp,$target,(Join-Path $backupDir 'register.replace.php'),$true)
 Write-Host 'BOTAO DO CADASTRO CORRIGIDO: CADASTRAR'
 Write-Host 'Atualize o cadastro com Ctrl + F5. Login e banco nao foram alterados.'
 Write-Host ('Backup: '+$backupDir)
} finally { if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force} }
