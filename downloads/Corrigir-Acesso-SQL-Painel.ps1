param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$configPath='C:\ProgramData\GlobalChasePanel\config.private.json'
if (!(Test-Path -LiteralPath $configPath)) { throw 'Configuracao privada nao encontrada. Execute primeiro Configurar-Painel.ps1.' }
if (!(Test-Path -LiteralPath $PhpPath)) { throw 'PHP nao encontrado no caminho informado.' }
$schemaFile=Join-Path $Painel 'sql\Instalar-Tabelas-Painel.sql'
$diagnostic=Join-Path $Painel 'tools\diagnose.php'
if (!(Test-Path -LiteralPath $schemaFile) -or !(Test-Path -LiteralPath $diagnostic)) { throw 'Pacote do painel incompleto. Confira o caminho -Painel.' }
$config=Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
if ($config.db.database -ine 'gc') { throw 'O banco configurado nao e gc. Nenhuma alteracao foi aplicada.' }
$builder=[System.Data.SqlClient.SqlConnectionStringBuilder]::new()
$builder['Data Source']=[string]$config.db.server
$builder['Initial Catalog']='gc'
$builder['Integrated Security']=$true
$builder['Encrypt']=$true
$builder['TrustServerCertificate']=$true
$builder['Connect Timeout']=10
$connection=[System.Data.SqlClient.SqlConnection]::new($builder.ConnectionString)
$transaction=$null
try {
    Write-Host '1/4 - Conectando com a autenticacao Windows da VPS...'
    $connection.Open()
    Write-Host 'AUTENTICACAO WINDOWS OK' -ForegroundColor Green
    $transaction=$connection.BeginTransaction()
    $command=$connection.CreateCommand()
    $command.Transaction=$transaction
    $command.CommandTimeout=30
    Write-Host '2/4 - Verificando tabelas exclusivas do painel...'
    $command.CommandText=[IO.File]::ReadAllText($schemaFile)
    [void]$command.ExecuteNonQuery()
    $sqlLogin='gc_panel_web_'+[guid]::NewGuid().ToString('N').Substring(0,10)
    $reuse=$false
    if ([string]$config.db.username -match '^gc_panel_web_[0-9a-f]{10}$' -and $config.db.password) {
        $command.CommandText='SELECT SUSER_ID(@login)'
        [void]$command.Parameters.Add('@login',[System.Data.SqlDbType]::NVarChar,128)
        $command.Parameters['@login'].Value=[string]$config.db.username
        $id=$command.ExecuteScalar()
        $command.Parameters.Clear()
        if ($id -ne [DBNull]::Value -and $null -ne $id) { $sqlLogin=[string]$config.db.username; $reuse=$true }
    }
    if ($reuse) {
        $sqlPassword=[string]$config.db.password
    } else {
        $bytes=New-Object byte[] 32
        $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
        $sqlPassword='Gc9!'+[Convert]::ToBase64String($bytes)
        $safePassword=$sqlPassword.Replace("'","''")
        $command.CommandText="USE [master]; CREATE LOGIN [$sqlLogin] WITH PASSWORD=N'$safePassword', DEFAULT_DATABASE=[gc], CHECK_POLICY=ON, CHECK_EXPIRATION=OFF; USE [gc]; CREATE USER [$sqlLogin] FOR LOGIN [$sqlLogin];"
        [void]$command.ExecuteNonQuery()
        $safePassword=$null
    }
    Write-Host '3/4 - Aplicando permissoes especificas para o painel...'
    # No server roles, db_owner or general CREATE TABLE permission are granted.
    $grants=@("GRANT CONNECT TO [$sqlLogin];")
    foreach ($table in @('Users','Characters','CashUsers','VCGAVirtualCash','UAGUserAuth','PanelAdminUsers','PanelAuditLog')) {
        $grants+="IF OBJECT_ID(N'dbo.$table',N'U') IS NOT NULL GRANT SELECT ON OBJECT::dbo.[$table] TO [$sqlLogin];"
    }
    $grants+="GRANT UPDATE (passwd,email) ON OBJECT::dbo.Users TO [$sqlLogin];"
    # INSERT is needed by the local create-admin CLI tool and confirmed-action audit.
    $grants+="GRANT INSERT ON OBJECT::dbo.PanelAdminUsers TO [$sqlLogin];"
    $grants+="GRANT INSERT ON OBJECT::dbo.PanelAuditLog TO [$sqlLogin];"
    $grants+="IF OBJECT_ID(N'dbo.US_WEB_LOGIN',N'P') IS NOT NULL GRANT EXECUTE ON OBJECT::dbo.US_WEB_LOGIN TO [$sqlLogin];"
    $command.CommandText=$grants -join "`r`n"
    [void]$command.ExecuteNonQuery()
    $transaction.Commit()
    $transaction=$null
    $command.CommandText=''
    $config.db.username=$sqlLogin
    $config.db.password=$sqlPassword
    $config.features.admin_writes=$false
    $config.features.register=$false
    $tempConfig=Join-Path (Split-Path -Parent $configPath) ('config-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try {
        [IO.File]::WriteAllText($tempConfig,($config | ConvertTo-Json -Depth 10),[Text.UTF8Encoding]::new($false))
        $backupConfig=Join-Path (Split-Path -Parent $configPath) ('config-before-'+[guid]::NewGuid().ToString('N')+'.bak')
        [IO.File]::Replace($tempConfig,$configPath,$backupConfig,$true)
    } finally { if (Test-Path -LiteralPath $tempConfig) { Remove-Item -LiteralPath $tempConfig -Force } }
    $sqlPassword=$null
    $config.db.password=$null
    Write-Host "Login SQL dedicado configurado: $sqlLogin"
} catch [System.Data.SqlClient.SqlException] {
    if ($transaction) { try { $transaction.Rollback() } catch {} }
    throw "Falha SQL com autenticacao Windows. Codigo: $($_.Exception.Number). Envie esse codigo; nao envie senhas."
} finally {
    if ($connection) { $connection.Dispose() }
    $sqlPassword=$null
    $safePassword=$null
}
Write-Host '4/4 - Testando o acesso pelo PHP...'
$env:GC_PANEL_CONFIG=$configPath
& $PhpPath $diagnostic
if ($LASTEXITCODE -ne 0) { throw 'A configuracao foi salva, mas o diagnostico PHP ainda falhou. Envie o resultado.' }
Write-Host 'ACESSO SQL DO PAINEL CORRIGIDO' -ForegroundColor Green
Write-Host 'A senha de admin, os componentes do jogo e as portas nao foram alterados.'
Write-Host 'Cadastro e alteracoes administrativas continuam desativados ate validar as procedures.'
