$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$folder='C:\ProgramData\GlobalChasePanel\payments'
$file=Join-Path $folder 'config.private.json'
if(Test-Path -LiteralPath $file){throw 'Configuracao de pagamentos ja existe e foi preservada. Nao repita as chaves; envie apenas esta mensagem.'}
Write-Host 'STRIPE TESTE + PAYPAL SANDBOX. Nenhuma cobranca sera criada.'
Write-Host 'As entradas abaixo ficam ocultas. Nao envie as chaves no chat.'
function Read-PrivateValue([string]$prompt){
 $secure=Read-Host $prompt -AsSecureString
 $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
 try{return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim()}finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr);$secure.Dispose()}
}
$stripe=Read-PrivateValue 'Stripe: Secret key de TESTE (sk_test_...)'
if($stripe -notmatch '^sk_test_[A-Za-z0-9]+$'){throw 'Use uma chave secreta Stripe de teste sk_test_. Nao use chave real ou publicavel.'}
$client=Read-PrivateValue 'PayPal Developer: Client ID do aplicativo SANDBOX'
$secret=Read-PrivateValue 'PayPal Developer: Secret do mesmo aplicativo SANDBOX'
if($client.Length -lt 10 -or $secret.Length -lt 10){throw 'Credenciais PayPal incompletas.'}
Write-Host 'Verificando Stripe sem criar cobrancas...'
try{$account=Invoke-RestMethod -Method Get -Uri 'https://api.stripe.com/v1/account' -Headers @{Authorization=('Bearer '+$stripe)} -TimeoutSec 30}catch{throw 'Stripe nao validou a chave de teste. Confira a chave e a conexao da VPS.'}
if($account.object -ne 'account'){throw 'Resposta Stripe inesperada.'}
Write-Host ('Stripe TESTE: OK. Pais da conta: '+$account.country)
Write-Host 'Verificando PayPal Sandbox sem criar pedidos...'
$basic=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($client+':'+$secret))
try{$token=Invoke-RestMethod -Method Post -Uri 'https://api-m.sandbox.paypal.com/v1/oauth2/token' -Headers @{Authorization=('Basic '+$basic)} -ContentType 'application/x-www-form-urlencoded' -Body 'grant_type=client_credentials' -TimeoutSec 30}catch{throw 'PayPal Sandbox nao validou as credenciais. Confira se ambas pertencem ao mesmo aplicativo Sandbox.'}
if(!$token.access_token -or $token.token_type -ne 'Bearer'){throw 'Resposta PayPal inesperada.'}
$token=$null;$basic=$null
Write-Host 'PayPal SANDBOX: OK.'
New-Item -ItemType Directory -Path $folder -Force|Out-Null
& icacls.exe $folder /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' 'IIS AppPool\GlobalChasePainel:(OI)(CI)RX'|Out-Null
if($LASTEXITCODE -ne 0){throw 'Nao foi possivel proteger a pasta privada. Configuracao nao foi salva.'}
$config=[ordered]@{
 schema_version=1
 enabled=$false
 mode='test'
 public_base_url='https://gblprivategames.com'
 cash_source=$null
 stripe=[ordered]@{currency='BRL';secret_key=$stripe;webhook_secret=''}
 paypal=[ordered]@{currencies=@('EUR','USD');client_id=$client;client_secret=$secret;webhook_id=''}
}
$utf8=New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($file,($config|ConvertTo-Json -Depth 10),$utf8)
$stripe=$null;$client=$null;$secret=$null;$config=$null
Write-Host 'CREDENCIAIS DE TESTE VALIDADAS E SALVAS NA VPS.'
Write-Host 'Pagamentos continuam DESATIVADOS. Webhooks e entrega automatica de Cash ainda precisam ser instalados e testados.'
Write-Host 'Envie somente as mensagens OK deste resultado. Nao envie o arquivo privado.'
