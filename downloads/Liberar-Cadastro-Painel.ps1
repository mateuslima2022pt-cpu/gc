param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$configPath='C:\ProgramData\GlobalChasePanel\config.private.json'
$helper=Join-Path $Painel 'GlobalChase\includes\register.php'
if(!(Test-Path -LiteralPath $helper) -or !(Test-Path -LiteralPath $configPath) -or !(Test-Path -LiteralPath $PhpPath)){throw 'Confira os caminhos do painel, configuracao e PHP.'}
$config=[IO.File]::ReadAllText($configPath)|ConvertFrom-Json
if($config.db.database -ine 'gc' -or [string]$config.db.username -notmatch '^gc_panel_web_[0-9a-f]{10}$'){throw 'Esta atualizacao exige o banco gc e o login dedicado do painel.'}
if($config.features.register){Write-Host 'Cadastro ja ativado. Nao foi alterado.';exit 0}
$backup=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('cadastro-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item -LiteralPath $configPath -Destination (Join-Path $backup 'config.private.json')
Copy-Item -LiteralPath $helper -Destination (Join-Path $backup 'register.php')
$base='https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/e6d7cba1f4d3679f4e2cdf0c068018211736f539/downloads/registration-v1'
$hashes=@{'register-wrapper.sql'='f83eb6dd05f2d650ab8e72c8bb5d0ee6246513508df0d2f853b0cf6fcb5e6942';'test-registration.php'='90b5ccf3aec7f317d1130e3c3645a062cf365b19f86d2779c6a0e96947e42c72'}
foreach($name in $hashes.Keys){$file=Join-Path $backup $name;Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile $file;if((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $hashes[$name]){throw "Integridade invalida: $name"}}
& $PhpPath -l (Join-Path $backup 'test-registration.php');if($LASTEXITCODE -ne 0){throw 'Teste PHP invalido.'}
$updated=[IO.File]::ReadAllText($helper)
if(!$updated.Contains('dbo.US_WEB_REGISTER_ACCOUNT') -and !$updated.Contains('dbo.PanelRegisterAccount')){throw 'Modulo de cadastro nao reconhecido.'}
$updated=$updated.Replace('dbo.US_WEB_REGISTER_ACCOUNT','dbo.PanelRegisterAccount').Replace('SELECT CharType,Level,Exp FROM dbo.Characters','SELECT CharType,Level,Exp,Promotion FROM dbo.Characters')
$condition="(int)`$c['Exp']!==2020"
if(!$updated.Contains("(int)`$c['Promotion']!==0")){
 if(!$updated.Contains($condition)){throw 'Validacao dos personagens nao reconhecida.'}
 $updated=$updated.Replace($condition,($condition+"||(int)`$c['Promotion']!==0"))
}
$helperTemp=Join-Path (Split-Path -Parent $helper) ('register-stage-'+[guid]::NewGuid().ToString('N')+'.php')
[IO.File]::WriteAllText($helperTemp,$updated,[Text.UTF8Encoding]::new($false))
& $PhpPath -l $helperTemp;if($LASTEXITCODE -ne 0){Remove-Item -LiteralPath $helperTemp;throw 'Validacao PHP falhou.'}
$builder=[System.Data.SqlClient.SqlConnectionStringBuilder]::new()
$builder['Data Source']=[string]$config.db.server;$builder['Initial Catalog']='gc';$builder['Integrated Security']=$true;$builder['Encrypt']=$true;$builder['TrustServerCertificate']=$true;$builder['Connect Timeout']=10
$connection=[System.Data.SqlClient.SqlConnection]::new($builder.ConnectionString)
$transaction=$null
try{
 Write-Host '1/4 - Validando rotina de cadastro pelo Windows...'
 $connection.Open();$cmd=$connection.CreateCommand();$cmd.CommandTimeout=45
 $cmd.CommandText="SELECT OBJECT_DEFINITION(OBJECT_ID(N'dbo.US_WEB_REGISTER_ACCOUNT'))"
 $original=[string]$cmd.ExecuteScalar();if(!$original){throw 'Procedure US_WEB_REGISTER_ACCOUNT nao encontrada.'}
 [IO.File]::WriteAllText((Join-Path $backup 'US_WEB_REGISTER_ACCOUNT.original.sql'),$original,[Text.UTF8Encoding]::new($false))
 if($original -notmatch '(?i)Billcrux' -or $original -notmatch '(?i)@@identity|scope_identity'){throw 'Procedure diferente da versao analisada. Cadastro mantido desativado.'}
 $cmd.CommandText="SELECT OBJECT_DEFINITION(OBJECT_ID(N'dbo.PanelRegisterAccount'))";$previous=[string]$cmd.ExecuteScalar();if($previous){[IO.File]::WriteAllText((Join-Path $backup 'PanelRegisterAccount.original.sql'),$previous,[Text.UTF8Encoding]::new($false))}
 $transaction=$connection.BeginTransaction();$cmd.Transaction=$transaction
 # Correct account identity retrieval without changing the legacy billing routine.
 $patched=[regex]::Replace($original,'(?i)@@identity','SCOPE_IDENTITY()')
 $patched=[regex]::Replace($patched,'(?i)\bCREATE\s+(?:OR\s+ALTER\s+)?PROC(?:EDURE)?\b','ALTER PROCEDURE',1)
 $cmd.CommandText=$patched;[void]$cmd.ExecuteNonQuery()
 $cmd.CommandText=[IO.File]::ReadAllText((Join-Path $backup 'register-wrapper.sql'));[void]$cmd.ExecuteNonQuery()
 $sqlLogin=[string]$config.db.username;$quoted='['+$sqlLogin+']'
 Write-Host '2/4 - Aplicando permissoes especificas do cadastro...'
 $cmd.CommandText="GRANT EXECUTE ON OBJECT::dbo.PanelRegisterAccount TO $quoted;"
 [void]$cmd.ExecuteNonQuery()
 # The existing registration procedure inserts into these two legacy billing tables.
 $cmd.CommandText="USE [Billcrux]; IF OBJECT_ID(N'dbo.tblUser',N'U') IS NULL OR OBJECT_ID(N'dbo.tblUserInfo',N'U') IS NULL THROW 50020,'Tabelas Billcrux nao encontradas.',1; IF USER_ID(N'$sqlLogin') IS NULL CREATE USER $quoted FOR LOGIN $quoted; GRANT CONNECT TO $quoted; GRANT INSERT ON OBJECT::dbo.tblUser TO $quoted; GRANT INSERT ON OBJECT::dbo.tblUserInfo TO $quoted; USE [gc];"
 [void]$cmd.ExecuteNonQuery()
 $transaction.Commit();$transaction=$null;$cmd.Transaction=$null
 Write-Host '3/4 - Testando cadastro com o acesso SQL do painel e rollback...'
 & $PhpPath (Join-Path $backup 'test-registration.php') $Painel
 if($LASTEXITCODE -ne 0){throw 'Teste reprovado. O cadastro permanece DESATIVADO. Envie a mensagem exibida acima.'}
 Write-Host '4/4 - Ativando somente o cadastro...'
 [IO.File]::Replace($helperTemp,$helper,(Join-Path $backup 'register.replace.php'),$true)
 $config.features | Add-Member -NotePropertyName register -NotePropertyValue $true -Force
 $config.features | Add-Member -NotePropertyName admin_writes -NotePropertyValue $false -Force
 $tempConfig=Join-Path (Split-Path -Parent $configPath) ('config-stage-'+[guid]::NewGuid().ToString('N')+'.json')
 [IO.File]::WriteAllText($tempConfig,($config|ConvertTo-Json -Depth 20),[Text.UTF8Encoding]::new($false))
 [IO.File]::Replace($tempConfig,$configPath,(Join-Path $backup 'config.replace.json'),$true)
 Write-Host 'CADASTRO DE JOGADORES LIBERADO'
 Write-Host 'Elesis / Lire / Arme: Nivel 1, Promotion 0, GP 500 e Cash 0.'
 Write-Host 'Atualize o cadastro com Ctrl + F5 e crie uma conta nova.'
 Write-Host 'Alteracoes administrativas continuam DESATIVADAS.'
 Write-Host ('Backup privado: '+$backup)
} catch {
 if($transaction){try{$transaction.Rollback()}catch{}}
 throw
} finally {
 $connection.Dispose()
 if(Test-Path -LiteralPath $helperTemp){Remove-Item -LiteralPath $helperTemp -Force}
}
