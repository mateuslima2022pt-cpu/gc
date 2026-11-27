param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$dashboard=Join-Path $Painel 'GlobalChase\jogador\dashboard.php'
if (!(Test-Path -LiteralPath $dashboard)) { throw 'Painel do jogador nao encontrado.' }
$source=[IO.File]::ReadAllText($dashboard)
$anchor=@'
if(!in_array($page,['overview','edit','buycash','guilds','founder'],true))$page='overview';
'@
$anchor=$anchor.Trim()
$redirect=@'
if($page==='buycash'){header('Location: /GlobalChase/jogador/comprar-cash.php');exit;}
'@
$redirect=$redirect.Trim()
if (!$source.Contains($redirect) -and !$source.Contains($anchor)) { throw 'Layout diferente do esperado. Nenhum arquivo foi alterado.' }
$stage=Join-Path $env:TEMP ('GlobalChase-Cash-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$base='https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/643ffa185ee39a19918c2d6f1e6005d545a71f44/downloads/cash-shop-v1'
$assets=@{
 'cash-catalog.php'=@{hash='e2d19933d48ebb32e9c87eebf27db164898bb01d6c530637aef29dc38fdf809f';target='GlobalChase\includes\cash-catalog.php'}
 'comprar-cash.php'=@{hash='6cdf4f26b9f005192f9c4dc3348402d2c9ff10c130cdf000a4504fae1e88a56e';target='GlobalChase\jogador\comprar-cash.php'}
 'cash.css'=@{hash='4b0f13235124467356e64937c23dfcfd309b49466eac7b928f2b4f9fbc9cb7b5';target='GlobalChase\assets\cash.css'}
}
foreach ($name in $assets.Keys) {
 $file=Join-Path $stage $name
 Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile $file
 if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $assets[$name].hash) { throw "Hash incorreto: $name" }
 if ($name.EndsWith('.php')) { & $PhpPath -l $file; if ($LASTEXITCODE -ne 0) { throw "Verificacao PHP falhou: $name. Nada foi aplicado." } }
}
if (!$source.Contains($redirect)) { $source=$source.Replace($anchor,$anchor+"`r`n"+$redirect) }
$updated=Join-Path $stage 'dashboard.php'
[IO.File]::WriteAllText($updated,$source,[Text.UTF8Encoding]::new($false))
& $PhpPath -l $updated
if ($LASTEXITCODE -ne 0) { throw 'Falha na verificacao da visao geral. Nada foi aplicado.' }
$backups=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('cash-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backups | Out-Null
Copy-Item -LiteralPath $dashboard -Destination (Join-Path $backups 'dashboard.php')
foreach ($name in $assets.Keys) {
 $target=Join-Path $Painel $assets[$name].target
 if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $target -Destination (Join-Path $backups $name) }
 Copy-Item -LiteralPath (Join-Path $stage $name) -Destination $target -Force
}
Copy-Item -LiteralPath $updated -Destination $dashboard -Force
Write-Host 'ABA COMPRAR CASH INSTALADA' -ForegroundColor Green
Write-Host 'Atualize o painel com F5 e abra Comprar Cash.'
Write-Host 'Seis pacotes configurados e previa do cupom LANCAMENTO20 com 20% de Cash extra.'
Write-Host 'PAGAMENTOS AINDA NAO ATIVADOS: o intermediador precisa ser configurado.'
Write-Host 'Nenhuma cobranca, credito de Cash ou alteracao SQL foi realizada.'
