param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$dashboard=Join-Path $Painel 'GlobalChase\jogador\dashboard.php'
$mirror=Join-Path $Painel 'GlobalChase\jogador\espelho.php'
if (!(Test-Path -LiteralPath $dashboard) -or !(Test-Path -LiteralPath $mirror)) { throw 'Instale primeiro a versao simples do espelho da Elesis.' }
$source=[IO.File]::ReadAllText($dashboard)
$old=@'
<?php if((int)$char['CharType']===0):?><a class="mirror-open" href="/GlobalChase/jogador/espelho.php">Ver espelho</a><?php endif;?>
'@
$new=@'
<?php if((int)$char['CharType']>=0 && (int)$char['CharType']<=5):?><a class="mirror-open" href="/GlobalChase/jogador/espelho.php?char=<?=(int)$char['CharType']?>">Ver espelho</a><?php endif;?>
'@
$old=$old.Trim();$new=$new.Trim()
if (!$source.Contains($old) -and !$source.Contains($new)) { throw 'Layout diferente do esperado. Nenhuma alteracao aplicada.' }
$updated=$source.Replace($old,$new)
$stage=Join-Path $env:TEMP ('GlobalChase-Espelho6-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$base='https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/3b46971bfa3c792538594117e1e684b4d2c1c44c/downloads/espelho-v2'
$hashes=@{
 'espelho.php'='9d8598e91f12a187ddad9b1ed8e3646667c9b830f1411b7943d532f1a78620ac'
 'mirror-character.php'='4b2cb285796ce4b43958b8c058aa6343422bd2457cb8ba684b9f1435e4a4d4ee'
}
foreach ($name in $hashes.Keys) {
 $out=Join-Path $stage $name
 Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile $out
 if ((Get-FileHash -LiteralPath $out -Algorithm SHA256).Hash -ne $hashes[$name]) { throw "Arquivo com hash diferente: $name" }
 & $PhpPath -l $out
 if ($LASTEXITCODE -ne 0) { throw "Falha na verificacao PHP: $name. Nada foi aplicado." }
}
$stagedDashboard=Join-Path $stage 'dashboard.php'
[IO.File]::WriteAllText($stagedDashboard,$updated,[Text.UTF8Encoding]::new($false))
& $PhpPath -l $stagedDashboard
if ($LASTEXITCODE -ne 0) { throw 'Falha ao validar a pagina principal. Nada foi aplicado.' }
$backupDir=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('espelho6-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backupDir | Out-Null
Copy-Item -LiteralPath $dashboard -Destination (Join-Path $backupDir 'dashboard.php')
Copy-Item -LiteralPath $mirror -Destination (Join-Path $backupDir 'espelho.php')
$helper=Join-Path $Painel 'GlobalChase\includes\mirror-character.php'
if (Test-Path -LiteralPath $helper) { Copy-Item -LiteralPath $helper -Destination (Join-Path $backupDir 'mirror-character.php') }
Copy-Item -LiteralPath (Join-Path $stage 'mirror-character.php') -Destination $helper -Force
Copy-Item -LiteralPath (Join-Path $stage 'espelho.php') -Destination $mirror -Force
Copy-Item -LiteralPath $stagedDashboard -Destination $dashboard -Force
Write-Host 'ESPELHO SIMPLES LIBERADO PARA OS SEIS PERSONAGENS' -ForegroundColor Green
Write-Host 'Elesis, Lire, Arme, Lass, Ryan e Ronan.'
Write-Host 'Atualize com F5 e use Ver espelho no personagem desejado.'
Write-Host 'Configuracao SQL, saldos e personagens da conta nao foram alterados.'
