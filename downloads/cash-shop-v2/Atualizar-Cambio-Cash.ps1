param([string]$PastaPrivada='C:\ProgramData\GlobalChasePanel')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
if (!(Test-Path -LiteralPath $PastaPrivada)) { throw 'Pasta privada do painel nao encontrada.' }
$data=Invoke-RestMethod -Uri 'https://open.er-api.com/v6/latest/BRL' -TimeoutSec 30
if ($data.result -ne 'success' -or $data.base_code -ne 'BRL') { throw 'O provedor nao retornou cotacoes validas de BRL.' }
$now=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$updated=[long]$data.time_last_update_unix
if ($updated -gt $now+300 -or $now-$updated -gt 172800) { throw 'O provedor retornou uma cotacao antiga ou com data invalida. O cache anterior foi preservado.' }
$rates=@{}
foreach ($code in @('EUR','USD')) {
 $value=[decimal]$data.rates.$code
 if ($value -le 0 -or $value -ge 1000) { throw "Cotacao invalida para $code." }
 $rates[$code]=$value.ToString('0.00000000',[Globalization.CultureInfo]::InvariantCulture)
}
$cache=@{base='BRL';source='ExchangeRate-API';updated_at=$updated;fetched_at=$now;rates=$rates}
$target=Join-Path $PastaPrivada 'exchange-rates.json'
$temp=Join-Path $PastaPrivada ('exchange-'+[guid]::NewGuid().ToString('N')+'.tmp')
try {
 [IO.File]::WriteAllText($temp,($cache|ConvertTo-Json -Depth 4),[Text.UTF8Encoding]::new($false))
 if (Test-Path -LiteralPath $target) {
  $backup=Join-Path $PastaPrivada ('exchange-before-'+[guid]::NewGuid().ToString('N')+'.bak')
  [IO.File]::Replace($temp,$target,$backup,$true)
  Remove-Item -LiteralPath $backup -Force
 } else { Move-Item -LiteralPath $temp -Destination $target }
} finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force } }
Write-Host ('Cotacao atualizada. Data do provedor (UTC): '+[DateTimeOffset]::FromUnixTimeSeconds($updated).ToString('yyyy-MM-dd HH:mm'))
