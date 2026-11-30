$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
$private='C:\ProgramData\GlobalChasePanel'
$panel=[IO.File]::ReadAllText(($private+'\config.private.json'))|ConvertFrom-Json
$builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source']=[string]$panel.db.server;$builder['Initial Catalog']=[string]$panel.db.database
$builder['Integrated Security']=$true;$builder['Encrypt']=$true;$builder['TrustServerCertificate']=$true;$builder['Connect Timeout']=10
$connection=New-Object System.Data.SqlClient.SqlConnection($builder.ConnectionString)
$utf8=New-Object System.Text.UTF8Encoding($false)
$backup='C:\GlobalChaseWeb\runtime\cash-online-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
New-Item -ItemType Directory -Path $backup|Out-Null
$tx=$null
$changed=New-Object System.Collections.Generic.List[object]
try{
 $connection.Open()
 $cmd=$connection.CreateCommand()
 $cmd.CommandText="SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.GPGCashDeliverV1'))"
 $original=[string]$cmd.ExecuteScalar()
 if(!$original){throw 'Procedure de entrega nao encontrada. Nenhuma alteracao realizada.'}
 $pattern="(?is)IF\s+@Connecting\s*=\s*1\s+BEGIN\s+IF\s+@Own\s*=\s*1\s+COMMIT\s*;\s*SELECT\s+'waiting_logout'\s+AS\s+Status\s*;\s*RETURN\s*;\s*END\s*;"
 if([regex]::Matches($original,$pattern).Count -ne 1){
  if($original.Contains('GPG_ALLOW_ONLINE_V1')){Write-Host 'Entrega online ja esta habilitada.';exit 0}
  throw 'Regra de logout diferente do esperado. Procedure preservada.'
 }
 foreach($guard in @("IF @Status='delivered'","IF @Status<>'paid'",'UPDATE dbo.CashUsers SET Cash=Cash+@Add','INSERT dbo.GPGCashCreditsV1','sp_getapplock')){
  if(!$original.Contains($guard)){throw ('Protecao esperada nao encontrada: '+$guard)}
 }
 $updated=[regex]::Replace($original,$pattern,'-- GPG_ALLOW_ONLINE_V1: credit confirmed orders regardless of connection state.')
 $updated=[regex]::Replace($updated,'(?is)\A\s*(?:CREATE(?:\s+OR\s+ALTER)?|ALTER)\s+PROC(?:EDURE)?\b','ALTER PROCEDURE')
 [IO.File]::WriteAllText(($backup+'\GPGCashDeliverV1.sql'),$original,$utf8)
 $root='C:\GlobalChasePainel-v0.2.0\GlobalChase'
 $files=@(
  @{path=($root+'\payments\status.php');pairs=@(
   @('Saia completamente do jogo. O Cash será entregue automaticamente após o logout.','O Cash será creditado automaticamente, mesmo com sua conta conectada ao jogo.')
  )},
  @{path=($root+'\assets\payments-ui.js');pairs=@(
   @('Saia completamente do jogo. O Cash será entregue automaticamente após o logout.','O Cash será creditado automaticamente, mesmo com sua conta conectada ao jogo.'),
   @('Completely exit the game. Cash will be delivered automatically after logout.','Cash will be credited automatically, even while your account is connected to the game.'),
   @('Sal completamente del juego. El Cash se entregará automáticamente después de salir.','El Cash se acreditará automáticamente, incluso con tu cuenta conectada al juego.')
  )},
  @{path=($root+'\includes\payments-ui.php');pairs=@(
   @('/GlobalChase/assets/payments-ui.js"','/GlobalChase/assets/payments-ui.js?v=online-1"')
  )}
 )
 foreach($file in $files){
  if(!(Test-Path -LiteralPath $file.path)){throw ('Arquivo nao encontrado: '+$file.path)}
  $old=[IO.File]::ReadAllText($file.path);$new=$old
  if($file.pairs.Count -eq 2 -and $file.pairs[0] -is [string] -and $file.pairs[1] -is [string]){
   $new=$new.Replace([string]$file.pairs[0],[string]$file.pairs[1])
  }else{foreach($pair in $file.pairs){$new=$new.Replace([string]$pair[0],[string]$pair[1])}}
  $safe=[IO.Path]::GetFileName($file.path)
  [IO.File]::WriteAllText(($backup+'\'+$safe),$old,$utf8)
  if($file.path.EndsWith('.php')){
   $temp=$file.path+'.online-check.php'
   [IO.File]::WriteAllText($temp,$new,$utf8)
   & 'C:\php\php.exe' -l $temp
   $lint=$LASTEXITCODE
   Remove-Item -LiteralPath $temp -Force
   if($lint -ne 0){throw 'Validacao PHP falhou; os originais foram preservados.'}
  }
  [void]$changed.Add([pscustomobject]@{path=$file.path;old=$old;new=$new})
 }
 $tx=$connection.BeginTransaction()
 $alter=$connection.CreateCommand();$alter.Transaction=$tx;$alter.CommandText=$updated
 [void]$alter.ExecuteNonQuery()
 foreach($file in $changed){[IO.File]::WriteAllText($file.path,$file.new,$utf8)}
 $tx.Commit();$tx.Dispose();$tx=$null
 Write-Host 'ENTREGA DE CASH ONLINE HABILITADA.'
 Write-Host 'Pagamento confirmado pode creditar com a conta online ou offline.'
 Write-Host 'Bloqueio por logout removido; transacao, saldo atomico e protecao contra credito duplicado preservados.'
 Write-Host 'Botao Recarregar do cliente nao foi alterado.'
 Write-Host ('Backup: '+$backup)
}catch{
 if($tx){$tx.Rollback();$tx.Dispose();$tx=$null}
 foreach($file in $changed){[IO.File]::WriteAllText($file.path,$file.old,$utf8)}
 throw
}finally{$connection.Dispose()}
try{
 Start-ScheduledTask -TaskName 'GlobalChase-Pagamentos-Teste'
 Write-Host 'Solicitado processamento dos pagamentos de teste pendentes.'
}catch{Write-Host 'A regra foi atualizada; a tarefa periodica processara os pedidos pendentes. Nao repita uma compra ja paga.'}
Write-Host 'Agora teste USD com ikki6 online, pacote menor e sem cupom. Nao use dados financeiros reais.'

