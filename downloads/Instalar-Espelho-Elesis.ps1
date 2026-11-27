param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$configPath='C:\ProgramData\GlobalChasePanel\config.private.json'
$dashboard=Join-Path $Painel 'GlobalChase\jogador\dashboard.php'
if (!(Test-Path -LiteralPath $dashboard) -or !(Test-Path -LiteralPath $configPath)) { throw 'Painel ou configuracao privada nao encontrados.' }
$source=[IO.File]::ReadAllText($dashboard)
$marker='</small></div></article><?php endforeach;?></div></section>'
$link='/GlobalChase/jogador/espelho.php'
if (!$source.Contains($link) -and ([regex]::Matches($source,[regex]::Escape($marker))).Count -ne 1) { throw 'Layout diferente do esperado. Nenhum arquivo foi alterado.' }
$workDir=Join-Path $env:TEMP ('Espelho-Elesis-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $workDir | Out-Null
$base='https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/f8c168d6f7447c237ea377ab521a819bbe392d85/downloads/espelho-v1'
$assets=@{
 'espelho.php'='a8289fd12753e7bc78bf5027365febf4e3941b104520a39c2ebc59fca19b788a'
 'espelho.css'='63b158abd646295cfb2c27d9a9411319cfdde5e18aa460dbea0c69a0d42b9097'
}
foreach ($name in $assets.Keys) {
    $out=Join-Path $workDir $name
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile $out
    if ((Get-FileHash -LiteralPath $out -Algorithm SHA256).Hash -ne $assets[$name]) { throw "Arquivo recebido com hash diferente: $name" }
}
& $PhpPath -l (Join-Path $workDir 'espelho.php')
if ($LASTEXITCODE -ne 0) { throw 'A nova pagina nao passou na verificacao PHP. Nada foi aplicado.' }
$config=Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$login=[string]$config.db.username
if ($login -notmatch '^gc_panel_web_[0-9a-f]{10}$' -or $config.db.database -ine 'gc') { throw 'Login dedicado ou banco diferente do esperado. Nenhuma permissao foi alterada.' }
$builder=[System.Data.SqlClient.SqlConnectionStringBuilder]::new()
$builder['Data Source']=[string]$config.db.server
$builder['Initial Catalog']='gc'
$builder['Integrated Security']=$true
$builder['Encrypt']=$true
$builder['TrustServerCertificate']=$true
$builder['Connect Timeout']=10
$connection=[System.Data.SqlClient.SqlConnection]::new($builder.ConnectionString)
try {
    $connection.Open()
    $command=$connection.CreateCommand()
    $command.CommandText="GRANT SELECT ON OBJECT::dbo.GEIEquipItem TO [$login]; GRANT SELECT ON OBJECT::dbo.GoodsInfoList TO [$login];"
    [void]$command.ExecuteNonQuery()
} finally { $connection.Dispose() }
$backupDir='C:\ProgramData\GlobalChasePanel\backups'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$backup=Join-Path $backupDir ('dashboard-antes-espelho-'+[guid]::NewGuid().ToString('N')+'.php')
Copy-Item -LiteralPath $dashboard -Destination $backup
Copy-Item -LiteralPath (Join-Path $workDir 'espelho.php') -Destination (Join-Path $Painel 'GlobalChase\jogador\espelho.php') -Force
Copy-Item -LiteralPath (Join-Path $workDir 'espelho.css') -Destination (Join-Path $Painel 'GlobalChase\assets\espelho.css') -Force
if (!$source.Contains($link)) {
    $replacement=@'
</small><?php if((int)$char['CharType']===0):?><a class="mirror-open" href="/GlobalChase/jogador/espelho.php">Ver espelho</a><?php endif;?></div></article><?php endforeach;?></div></section>
'@
    $source=$source.Replace($marker,$replacement)
}
if (!$source.Contains('/GlobalChase/assets/espelho.css')) {
    $source=$source.Replace('</head>','<link rel="stylesheet" href="/GlobalChase/assets/espelho.css?v=1"></head>')
}
[IO.File]::WriteAllText($dashboard,$source,[Text.UTF8Encoding]::new($false))
Write-Host 'ESPELHO DA ELESIS - LEITURA DE EQUIPAMENTOS INSTALADA' -ForegroundColor Green
Write-Host 'Atualize o painel com F5 e clique em Ver espelho na Elesis.'
Write-Host 'A imagem ainda e uma referencia. Os nomes dos equipamentos sao lidos do banco.'
Write-Host 'Nenhum equipamento, personagem ou saldo foi alterado.'
