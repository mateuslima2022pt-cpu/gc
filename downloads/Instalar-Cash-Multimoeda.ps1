param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Abra o PowerShell como Administrador.' }
$purchase=Join-Path $Painel 'GlobalChase\jogador\comprar-cash.php'
$private='C:\ProgramData\GlobalChasePanel'
if (!(Test-Path -LiteralPath $purchase) -or !(Test-Path -LiteralPath (Join-Path $private 'config.private.json'))) { throw 'Instale primeiro a aba Comprar Cash e configure o painel.' }
$stage=Join-Path $env:TEMP ('GlobalChase-Moedas-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$base='https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/e799f393b9bc6222b4b41f4164cf928459ded342/downloads/cash-shop-v2'
$files=@{
 'cash-fx.php'=@{hash='9226c6ad27e36032d0eeaee5dfe7ac84ea8934d828256ed4d12d1e56868bae84';target=(Join-Path $Painel 'GlobalChase\includes\cash-fx.php')}
 'comprar-cash.php'=@{hash='6940360a579841bac9abc2e114e7e98da4defbc1ef95869995d1555cde7d237d';target=$purchase}
 'cash.css'=@{hash='974dca981e5800db86ebea6275d6e451177a0bf6d52d92fa51f9187bfb0c2933';target=(Join-Path $Painel 'GlobalChase\assets\cash.css')}
 'Atualizar-Cambio-Cash.ps1'=@{hash='0d6f822eb844101c017bf0e26400e9e313471ad11111b446b36d5d478cd5b555';target=(Join-Path $private 'Atualizar-Cambio-Cash.ps1')}
}
foreach ($name in $files.Keys) {
 $file=Join-Path $stage $name
 Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile $file
 if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $files[$name].hash) { throw "Hash incorreto: $name" }
 if ($name.EndsWith('.php')) { & $PhpPath -l $file; if ($LASTEXITCODE -ne 0) { throw "Verificacao PHP falhou: $name" } }
}
$taskName='GlobalChase-Cash-ExchangeRates'
$existing=Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($existing -and !(@($existing.Actions | Where-Object Arguments -like '*GlobalChasePanel*Atualizar-Cambio-Cash.ps1*').Count -gt 0)) { throw 'Ja existe uma tarefa com esse nome e outro comando. Ela foi preservada.' }
$backups=Join-Path (Join-Path $private 'backups') ('cash-moedas-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backups | Out-Null
foreach ($name in $files.Keys) {
 $target=$files[$name].target
 if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $target -Destination (Join-Path $backups $name) }
 Copy-Item -LiteralPath (Join-Path $stage $name) -Destination $target -Force
}
$updater=Join-Path $private 'Atualizar-Cambio-Cash.ps1'
$windowsPowerShell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
& $windowsPowerShell -NoProfile -ExecutionPolicy Bypass -File $updater
$rateExit=$LASTEXITCODE
$arguments='-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "'+$updater+'"'
$action=New-ScheduledTaskAction -Execute $windowsPowerShell -Argument $arguments
$trigger=New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(60) -RepetitionInterval (New-TimeSpan -Hours 1)
$account=New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings=New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $account -Settings $settings -Force | Out-Null
Write-Host 'SELECAO BRL / EUR / USD INSTALADA' -ForegroundColor Green
if ($rateExit -ne 0) { Write-Host 'O provedor de cambio nao respondeu. BRL continua disponivel; EUR/USD ficam desativados ate uma cotacao valida.' -ForegroundColor Yellow }
Write-Host 'O cache e consultado a cada hora; a fonte gratuita publica cotacoes uma vez ao dia.'
Write-Host 'Atualize o painel com F5 e abra Comprar Cash.'
Write-Host 'Pagamentos Stripe/PayPal e creditos de Cash ainda nao foram ativados.'
