$ErrorActionPreference='Stop'
$base='C:\GlobalChaseWeb';$config=$base+'\Caddyfile-publico';$exe=$base+'\caddy.exe';$task='GlobalChase-Web-Publico'
$shop='C:\GlobalChasePainel-v0.2.0\GlobalChase\jogador\comprar-cash.php'
if(!(Test-Path -LiteralPath $shop)){throw 'Pagina da loja nao encontrada. Nenhum arquivo alterado.'}
$original=[IO.File]::ReadAllText($shop);$caddyOriginal=[IO.File]::ReadAllText($config)
$anchor='@alias path_regexp alias ^/painelglobalchase(?:/|$)'
if(!$caddyOriginal.Contains($anchor) -or $caddyOriginal.Contains('# gc-shop-url-v1')){throw 'Configuracao diferente do esperado ou alteracao ja aplicada.'}
$routes=@'
# gc-shop-url-v1
  @oldShop {
   method GET HEAD
   path_regexp oldShop ^/GlobalChase/jogador/comprar-cash\.php$
  }
  redir @oldShop /GlobalChase/jogador/Loja 302
  @prettyShop path_regexp prettyShop ^/GlobalChase/jogador/Loja/?$
  rewrite @prettyShop /GlobalChase/jogador/comprar-cash.php
'@
$caddyUpdated=$caddyOriginal.Replace($anchor,$routes+[Environment]::NewLine+'  '+$anchor)
$utf8=New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText(($config+'.shop-test'),$caddyUpdated,$utf8)
& $exe validate --config ($config+'.shop-test') --adapter caddyfile
if($LASTEXITCODE -ne 0){throw 'Validacao Caddy falhou; os originais foram preservados.'}
$pattern='(?is)<h1\b[^>]*>\s*Comprar\s+Cash\s*</h1>'
if(![regex]::IsMatch($original,$pattern)){throw 'Titulo Comprar Cash diferente do esperado; arquivo preservado.'}
$updated=[regex]::Replace($original,$pattern,'')
$updated=[regex]::Replace($updated,'(?is)(<title>)(.*?)(</title>)','$1Global Chase · Loja$3')
$updated=[regex]::Replace($updated,'(?i)<body\b','<body data-gc-shop="1"')
$updated=$updated.Replace('</head>','<link rel="stylesheet" href="/GlobalChase/assets/shop-visual-v1.css"></head>')
$css=@'
body[data-gc-shop="1"] .top{height:auto;min-height:260px}
body[data-gc-shop="1"] .topin{position:relative;display:grid!important;grid-template-columns:1fr!important;justify-items:center;align-items:center;padding:20px 25px!important;min-height:260px}
body[data-gc-shop="1"] .top .logo{display:block;width:420px;max-width:72vw;height:220px;object-fit:contain;margin:0 auto;justify-self:center}
body[data-gc-shop="1"] .topright{position:absolute;top:24px;right:25px;margin:0}
body[data-gc-shop="1"] .cash-page{margin-top:0}
body[data-gc-shop="1"] .cash-page>.hero{min-height:100px;padding-top:10px;text-align:center}
@media(max-width:760px){body[data-gc-shop="1"] .topin{display:flex!important;flex-direction:column;min-height:0;padding-top:50px!important;gap:12px}body[data-gc-shop="1"] .topright{position:static;justify-content:center;flex-wrap:wrap}body[data-gc-shop="1"] .top .logo{width:340px;max-width:85vw;height:190px}}
'@
$temp=$shop+'.shop-test.php';[IO.File]::WriteAllText($temp,$updated,$utf8)
& 'C:\php\php.exe' -l $temp
$lint=$LASTEXITCODE
Remove-Item -LiteralPath $temp -Force
if($lint -ne 0){throw 'Validacao PHP falhou; original preservado.'}
$backup=$base+'\runtime\shop-backup-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
New-Item -ItemType Directory -Path $backup|Out-Null
Copy-Item -LiteralPath $shop -Destination ($backup+'\comprar-cash.php')
Copy-Item -LiteralPath $config -Destination ($backup+'\Caddyfile-publico')
$cssPath='C:\GlobalChasePainel-v0.2.0\GlobalChase\assets\shop-visual-v1.css'
if(Test-Path -LiteralPath $cssPath){throw 'Arquivo visual ja existe. Nada foi substituido.'}
try{
 Stop-ScheduledTask -TaskName $task
 for($i=0;$i -lt 10;$i++){if(!(Get-NetTCPConnection -LocalPort 443 -State Listen -ErrorAction SilentlyContinue)){break};Start-Sleep -Seconds 1}
 if(Get-NetTCPConnection -LocalPort 443 -State Listen -ErrorAction SilentlyContinue){throw 'Porta 443 ainda ocupada.'}
 [IO.File]::WriteAllText($config,$caddyUpdated,$utf8)
 [IO.File]::WriteAllText($shop,$updated,$utf8)
 [IO.File]::WriteAllText($cssPath,$css,$utf8)
 Start-ScheduledTask -TaskName $task
 $response=$null
 for($i=0;$i -lt 8;$i++){try{$response=Invoke-WebRequest -UseBasicParsing -Uri 'https://gblprivategames.com/GlobalChase/jogador/Loja' -TimeoutSec 10 -ErrorAction Stop;break}catch{Start-Sleep -Seconds 2}}
 if(!$response -or $response.StatusCode -ne 200){throw 'O acesso publico nao respondeu.'}
 Write-Host 'LOJA ATUALIZADA'
 Write-Host 'Endereco: https://gblprivategames.com/GlobalChase/jogador/Loja'
 Write-Host 'Titulo Comprar Cash removido. Logo ampliada e centralizada apenas na loja.'
 Write-Host 'Entre na sua conta e abra a Loja para conferir. Pacotes e pagamentos preservados.'
 Write-Host ('Backup: '+$backup)
}catch{
 $failure=$_.Exception.Message
 Stop-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
 [IO.File]::WriteAllText($config,$caddyOriginal,$utf8)
 [IO.File]::WriteAllText($shop,$original,$utf8)
 Remove-Item -LiteralPath $cssPath -Force -ErrorAction SilentlyContinue
 Start-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
 throw ('Originais restaurados. '+$failure)
}
