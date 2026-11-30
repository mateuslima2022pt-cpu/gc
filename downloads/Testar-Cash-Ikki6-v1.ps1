param([switch]$Reverter)
$ErrorActionPreference='Stop'
$login='ikki6';$delta=10
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
$folder='C:\ProgramData\GlobalChasePanel\payments'
$journal=Join-Path $folder 'probe-ikki6-cashusers-v1.json'
$utf8=New-Object System.Text.UTF8Encoding($false)
$mutex=New-Object Threading.Mutex($false,'Global\GlobalChaseCashProbeIkki6')
$owned=$false;$connection=$null;$tx=$null
try{
 $owned=$mutex.WaitOne(0)
 if(!$owned){throw 'Outro teste desta conta esta em andamento.'}
 if(!$Reverter -and (Test-Path -LiteralPath $journal)){throw 'Este teste ja foi registrado. Nao foi aplicado credito novamente. Use -Reverter depois da verificacao no cliente.'}
 if($Reverter -and !(Test-Path -LiteralPath $journal)){throw 'Registro do teste nao encontrado. Nenhum saldo foi alterado.'}
 $config=[IO.File]::ReadAllText('C:\ProgramData\GlobalChasePanel\config.private.json')|ConvertFrom-Json
 $payConfig=[IO.File]::ReadAllText((Join-Path $folder 'config.private.json'))|ConvertFrom-Json
 if($payConfig.enabled){throw 'Checkout habilitado. O teste de saldo foi bloqueado.'}
 $builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
 $builder['Data Source']=[string]$config.db.server;$builder['Initial Catalog']=[string]$config.db.database
 $builder['Integrated Security']=$true;$builder['Encrypt']=$true;$builder['TrustServerCertificate']=$true;$builder['Connect Timeout']=10
 $connection=New-Object System.Data.SqlClient.SqlConnection($builder.ConnectionString)
 $connection.Open();$tx=$connection.BeginTransaction([Data.IsolationLevel]::Serializable)
 $cmd=$connection.CreateCommand();$cmd.Transaction=$tx
 $cmd.CommandText=@'
SELECT LoginUID,Connecting,
 (SELECT COUNT(*) FROM dbo.CashUsers WITH(UPDLOCK,HOLDLOCK) WHERE Login=@Login) AS CashRows,
 (SELECT MAX(Cash) FROM dbo.CashUsers WITH(UPDLOCK,HOLDLOCK) WHERE Login=@Login) AS Cash
FROM dbo.Users WITH(UPDLOCK,HOLDLOCK) WHERE Login=@Login;
'@
 [void]$cmd.Parameters.Add('@Login',[Data.SqlDbType]::NVarChar,20);$cmd.Parameters['@Login'].Value=$login
 $reader=$cmd.ExecuteReader()
 try{
  if(!$reader.Read()){throw 'Conta de teste nao encontrada.'}
  $uid=[int]$reader['LoginUID'];$online=[bool]$reader['Connecting'];$rows=[int]$reader['CashRows']
  if($rows -ne 1 -or $reader['Cash'] -is [DBNull]){throw 'Saldo CashUsers ausente ou duplicado. Nenhum credito aplicado.'}
  $current=[long]$reader['Cash']
  if($reader.Read()){throw 'Login duplicado. Teste bloqueado.'}
 }finally{$reader.Dispose()}
 if($online){throw 'A conta ikki6 ainda esta conectada. Saia completamente do jogo e execute novamente.'}
 if($Reverter){
  $record=[IO.File]::ReadAllText($journal)|ConvertFrom-Json
  if($record.login -ne $login -or [int]$record.uid -ne $uid -or $record.source -ne 'CashUsers' -or [int]$record.delta -ne $delta){throw 'Registro do teste inconsistente. Nenhuma alteracao realizada.'}
  $original=[long]$record.original
  if($record.status -eq 'reverted'){Write-Host 'Teste ja revertido. Nenhuma alteracao realizada.';$tx.Rollback();$tx=$null;exit 0}
  if($current -eq $original -and $record.status -eq 'prepared'){
   $tx.Commit();$tx=$null;$record.status='reverted';[IO.File]::WriteAllText($journal,($record|ConvertTo-Json),$utf8)
   Write-Host 'O credito nao havia sido confirmado. Saldo original preservado.';exit 0
  }
  if($current -ne $original+$delta){throw 'O saldo mudou desde o teste. A reversao automatica foi bloqueada para nao sobrescrever outras movimentacoes. Envie esta mensagem.'}
  $target=$original
 }else{
  $original=$current
  if($current -lt 0 -or $current -gt 2147483637){throw 'Saldo fora do limite seguro para teste.'}
  $target=$current+$delta
  $record=[pscustomobject]@{login=$login;uid=$uid;source='CashUsers';original=$original;delta=$delta;expected=$target;status='prepared';created_utc=[DateTime]::UtcNow.ToString('o')}
  [IO.File]::WriteAllText($journal,($record|ConvertTo-Json),$utf8)
 }
 $update=$connection.CreateCommand();$update.Transaction=$tx
 $update.CommandText='UPDATE dbo.CashUsers SET Cash=@Target WHERE Login=@Login AND Cash=@Expected;'
 [void]$update.Parameters.Add('@Target',[Data.SqlDbType]::Int);$update.Parameters['@Target'].Value=[int]$target
 [void]$update.Parameters.Add('@Expected',[Data.SqlDbType]::Int);$update.Parameters['@Expected'].Value=[int]$current
 [void]$update.Parameters.Add('@Login',[Data.SqlDbType]::NVarChar,20);$update.Parameters['@Login'].Value=$login
 if($update.ExecuteNonQuery() -ne 1){throw 'Saldo mudou durante o teste. Transacao cancelada.'}
 $tx.Commit();$tx=$null
 if($Reverter){$record.status='reverted'}else{$record.status='applied'}
 [IO.File]::WriteAllText($journal,($record|ConvertTo-Json),$utf8)
 Write-Host ('Conta: '+$login+' | Tabela: CashUsers | Antes: '+$current+' | Agora: '+$target)
 if($Reverter){Write-Host 'OS 10 PONTOS TEMPORARIOS FORAM REVERTIDOS.'}else{
  Write-Host 'TESTE APLICADO UMA UNICA VEZ. VCGAVirtualCash nao foi alterada.'
  Write-Host 'Entre no cliente e confira se o saldo CASH aumentou 10. Nao gaste pontos.'
  Write-Host 'Informe o resultado; depois saia do jogo para reverter com o parametro -Reverter.'
 }
}finally{
 if($tx){$tx.Rollback();$tx.Dispose()}
 if($connection){$connection.Dispose()}
 if($owned){$mutex.ReleaseMutex()}
 $mutex.Dispose()
}
