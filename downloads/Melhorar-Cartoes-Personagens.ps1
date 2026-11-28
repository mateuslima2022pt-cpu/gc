param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$dashboard=Join-Path $Painel 'GlobalChase\jogador\dashboard.php'
$assets=Join-Path $Painel 'GlobalChase\assets'
if (!(Test-Path -LiteralPath $dashboard) -or !(Test-Path -LiteralPath $PhpPath)) { throw 'Confira o caminho do painel e do PHP.' }
$content=[IO.File]::ReadAllText($dashboard)
$old='<article class="character-card">'
$new='<article class="character-card" data-character="<?=(int)$char[''CharType'']?>">'
if (!$content.Contains($old) -and !$content.Contains($new)) { throw 'Formato dos cartoes nao reconhecido. Nenhum arquivo alterado.' }
if (!$content.Contains('</head>')) { throw 'Cabecalho nao reconhecido.' }
$stage=Join-Path $env:TEMP ('GlobalChase-Cartoes-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$encoded=Join-Path $stage 'portraits.b64'
Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/0cebc6554809fe00821a3e87ccc2e81266b3cf13/downloads/character-cards-v1/portraits.png.b64' -OutFile $encoded
$image=Join-Path $stage 'character-portraits.png'
[IO.File]::WriteAllBytes($image,[Convert]::FromBase64String([IO.File]::ReadAllText($encoded)))
if ((Get-FileHash -LiteralPath $image -Algorithm SHA256).Hash -ne '39c4a8ad4323c6d54c620d078436174547134bf199056ff2ac94dd3a47ffbc4a') { throw 'Integridade da imagem invalida. Nada instalado.' }
$css=@'
.character-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:20px;padding:14px 0}
.character-grid .character-card{position:relative;isolation:isolate;overflow:hidden;min-height:350px;padding:24px;display:flex;flex-direction:column;justify-content:flex-end;align-items:stretch;gap:0;border:1px solid #947343;border-radius:8px;background:#1a1116;box-shadow:0 8px 22px #0005}
.character-card:before{content:"";position:absolute;inset:0;z-index:-2;background-image:url('/GlobalChase/assets/character-portraits.png');background-repeat:no-repeat;background-size:300% 200%;opacity:0}
.character-card[data-character="0"]:before{background-position:0% 0%;opacity:1}.character-card[data-character="1"]:before{background-position:50% 0%;opacity:1}.character-card[data-character="2"]:before{background-position:100% 0%;opacity:1}.character-card[data-character="3"]:before{background-position:0% 100%;opacity:1}.character-card[data-character="4"]:before{background-position:50% 100%;opacity:1}.character-card[data-character="5"]:before{background-position:100% 100%;opacity:1}
.character-card:after{content:"";position:absolute;inset:0;z-index:-1;background:linear-gradient(180deg,transparent 25%,#12080b18 40%,#12080bed 72%,#12080b 100%)}
.character-card[data-character="0"]>.portrait,.character-card[data-character="1"]>.portrait,.character-card[data-character="2"]>.portrait,.character-card[data-character="3"]>.portrait,.character-card[data-character="4"]>.portrait,.character-card[data-character="5"]>.portrait{display:none}
.character-grid .character-card>.portrait{width:140px;height:140px;object-fit:contain;border-radius:0;align-self:center;margin-bottom:20px}
.character-grid .character-card b{font:bold 27px Georgia,serif;color:#ffe0a5;display:block;text-shadow:0 2px 7px #000}
.character-grid .character-card small{font:15px/1.7 Arial,sans-serif;color:#f3dfbd;display:block;margin-top:8px}
.character-grid .character-card .mirror-open{display:inline-flex;justify-content:center;align-items:center;min-height:42px;margin-top:16px;padding:9px 20px;background:#d9bd87;color:#20150c;border:1px solid #f3d9a2;border-radius:3px;font:bold 14px Arial,sans-serif;text-decoration:none}
.character-grid .character-card .mirror-open:hover{background:#f3d9a2}.character-grid .character-card .mirror-open:focus-visible{outline:2px solid white;outline-offset:4px}
@media(max-width:1100px){.character-grid{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media(max-width:600px){.character-grid{grid-template-columns:1fr;gap:16px}.character-grid .character-card{min-height:370px}}
'@
$content=$content.Replace($old,$new)
$link='<link rel="stylesheet" href="/GlobalChase/assets/character-cards.css?v=1">'
if (!$content.Contains('/GlobalChase/assets/character-cards.css')) { $content=$content.Replace('</head>',($link+'</head>')) }
$temp=Join-Path (Split-Path -Parent $dashboard) ('cards-check-'+[guid]::NewGuid().ToString('N')+'.php')
try {
 [IO.File]::WriteAllText($temp,$content,[Text.UTF8Encoding]::new($false))
 & $PhpPath -l $temp
 if ($LASTEXITCODE -ne 0) { throw 'Validacao PHP falhou. Painel original preservado.' }
 $backup=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('cartoes-'+[guid]::NewGuid().ToString('N'))
 New-Item -ItemType Directory -Path $backup | Out-Null
 Copy-Item -LiteralPath $dashboard -Destination (Join-Path $backup 'dashboard.php')
 foreach($name in @('character-cards.css','character-portraits.png')) { $path=Join-Path $assets $name; if(Test-Path -LiteralPath $path){Copy-Item -LiteralPath $path -Destination (Join-Path $backup $name)} }
 Copy-Item -LiteralPath $image -Destination (Join-Path $assets 'character-portraits.png') -Force
 [IO.File]::WriteAllText((Join-Path $assets 'character-cards.css'),$css,[Text.UTF8Encoding]::new($false))
 [IO.File]::Replace($temp,$dashboard,(Join-Path $backup 'dashboard.replace.php'),$true)
 Write-Host 'NOVOS CARTOES DE PERSONAGENS INSTALADOS'
 Write-Host 'Atualize o painel com Ctrl + F5.'
 Write-Host 'Nivel, classe e links do espelho preservados. Nenhuma alteracao no banco.'
 Write-Host ('Backup: '+$backup)
} finally { if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force} }
