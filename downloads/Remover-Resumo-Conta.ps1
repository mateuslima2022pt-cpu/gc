param([string]$Painel='C:\GlobalChasePainel-v0.2.0')
$ErrorActionPreference='Stop'
$path=Join-Path $Painel 'GlobalChase\jogador\dashboard.php'
if (!(Test-Path -LiteralPath $path)) { throw 'Arquivo do painel do jogador nao encontrado.' }
$source=[IO.File]::ReadAllText($path)
$pattern='(?s)<section class="card metal"><h2>Minha conta</h2>.*?</section>'
$found=[regex]::Matches($source,$pattern)
if ($found.Count -eq 0) {
    if (!$source.Contains('<h2>Minha conta</h2>')) { Write-Host 'O quadro Minha conta ja foi removido.';exit 0 }
    throw 'Layout diferente do esperado. Nenhum arquivo foi alterado.'
}
if ($found.Count -ne 1) { throw 'Mais de um quadro encontrado. Nenhum arquivo foi alterado.' }
$updated=[regex]::Replace($source,$pattern,'')
$backupDir='C:\ProgramData\GlobalChasePanel\backups'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$backup=Join-Path $backupDir ('dashboard-antes-resumo-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N')+'.php')
Copy-Item -LiteralPath $path -Destination $backup
[IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($false))
Write-Host 'Quadro Minha conta removido da visao geral do jogador.' -ForegroundColor Green
Write-Host 'Atualize a pagina com F5. Nao e preciso reiniciar o painel.'
