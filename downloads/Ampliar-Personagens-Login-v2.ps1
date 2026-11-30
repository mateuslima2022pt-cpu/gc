param([string]$Painel='C:\GlobalChasePainel-v0.2.0')
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$assets=Join-Path $Painel 'GlobalChase\assets\celestial'
$cssFile=Join-Path $assets 'auth-celestial.css';$imageFile=Join-Path $assets 'auth-classic-heroes.png'
if(!(Test-Path -LiteralPath $cssFile)){throw 'Instale primeiro o visual celeste do login e cadastro.'}
$backup=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('herois-acesso-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup|Out-Null
Copy-Item -LiteralPath $cssFile -Destination (Join-Path $backup 'auth-celestial.css')
$imageExisted=Test-Path -LiteralPath $imageFile
if($imageExisted){Copy-Item -LiteralPath $imageFile -Destination (Join-Path $backup 'auth-classic-heroes.png')}
$encoded=Join-Path $backup 'heroes.b64';$image=Join-Path $backup 'heroes-stage.png'
Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/mateuslima2022pt-cpu/gc/3faf576f50004b98e8987edab531e450f595bb8b/downloads/auth-heroes-v2/classic-heroes.png.b64' -OutFile $encoded
[IO.File]::WriteAllBytes($image,[Convert]::FromBase64String([IO.File]::ReadAllText($encoded)))
if((Get-FileHash -LiteralPath $image -Algorithm SHA256).Hash -ne '1ac117e9c1cb9ddab3d91e6ff615c6750517a84e4140abb2fc3c5e44fcc5fd9e'){throw 'Integridade da imagem invalida. Visual anterior preservado.'}
$content=[IO.File]::ReadAllText($cssFile)
$style=@'
/* gpg-auth-six-heroes-v2 */
.gpg-auth-decoration:before,.gpg-auth-decoration:after{content:"";display:block;top:auto;bottom:-5px;width:min(720px,40vw);height:min(810px,90vh);background-image:url('/GlobalChase/assets/celestial/auth-classic-heroes.png');background-size:200% auto;background-repeat:no-repeat;-webkit-mask-image:none;mask-image:none;opacity:1;filter:drop-shadow(0 0 18px #485de744);transform:none;animation:gpgHeroTeamFloat 9s ease-in-out infinite}
.gpg-auth-decoration:before{left:max(0px,calc(50% - 1000px));right:auto;background-position:left bottom}
.gpg-auth-decoration:after{right:max(0px,calc(50% - 1000px));left:auto;background-position:right bottom;animation-delay:-4.5s}
@keyframes gpgHeroTeamFloat{0%,100%{transform:translateY(0)}50%{transform:translateY(-5px)}}
@media(max-width:1100px){.gpg-auth-decoration:before,.gpg-auth-decoration:after{display:none}}
@media(prefers-reduced-motion:reduce){.gpg-auth-decoration:before,.gpg-auth-decoration:after{animation:none!important;transform:none!important}}
'@
if(!$content.Contains('gpg-auth-six-heroes-v2')){$content+="`r`n"+$style}
$temp=Join-Path $assets ('heroes-style-'+[guid]::NewGuid().ToString('N')+'.css')
try{
 [IO.File]::WriteAllText($temp,$content,[Text.UTF8Encoding]::new($false))
 Copy-Item -LiteralPath $image -Destination $imageFile -Force
 [IO.File]::Replace($temp,$cssFile,(Join-Path $backup 'auth-celestial.replace.css'),$true)
}catch{if($imageExisted){Copy-Item -LiteralPath (Join-Path $backup 'auth-classic-heroes.png') -Destination $imageFile -Force}else{if(Test-Path -LiteralPath $imageFile){Remove-Item -LiteralPath $imageFile -Force}};throw}
finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
Write-Host 'SEIS PERSONAGENS CLASSICOS INSTALADOS NO LOGIN E CADASTRO'
Write-Host 'Atualize com Ctrl + F5. Artes maiores nas laterais; formulario preservado.'
Write-Host 'Em telas pequenas, a arte lateral e ocultada para manter os campos acessiveis.'
Write-Host 'PT / EN / ES, cadastro, banco e emails nao foram alterados.'
Write-Host ('Backup: '+$backup)
