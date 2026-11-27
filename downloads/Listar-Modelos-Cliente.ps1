param([string]$Cliente='C:\GrandChaseS2\03_Cliente',[string]$Saida='C:\GlobalChasePainel-v0.2.0\Modelos-Cliente.csv')
$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath $Cliente -PathType Container)) { throw "Pasta do cliente nao encontrada: $Cliente. Informe -Cliente com a pasta do jogo que voce utiliza." }
$root=(Resolve-Path -LiteralPath $Cliente).Path.TrimEnd('\')
$rows=[System.Collections.Generic.List[object]]::new()
$extensions=@('.p3m','.frm','.dds','.tga','.bmp','.png','.jpg','.jpeg','.gltf','.glb')
$files=@(Get-ChildItem -LiteralPath $root -Recurse -File)
$komCount=0
foreach ($file in $files) {
    $relative=$file.FullName.Substring($root.Length).TrimStart('\')
    if ($file.Extension.ToLowerInvariant() -in $extensions) {
        $rows.Add([pscustomobject]@{Arquivo=$relative;Conteudo='';Tipo=$file.Extension.ToLowerInvariant();Tamanho=$file.Length;Formato='arquivo solto'})
        continue
    }
    if ($file.Extension -ine '.kom') { continue }
    $komCount++
    $stream=$null;$reader=$null
    try {
        $stream=[IO.File]::Open($file.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
        $reader=[IO.BinaryReader]::new($stream)
        $header=$reader.ReadBytes(60)
        $format='KOM nao identificado'
        if ($header.Length -eq 60 -and [Text.Encoding]::ASCII.GetString($header).StartsWith('KOG GC TEAM MASSFILE V.0.2.')) {
            $count=[BitConverter]::ToUInt32($header,52)
            if ($count -lt 1 -or $count -gt 500000 -or (60+[long]$count*72) -gt $stream.Length) { throw 'Indice KOM inconsistente.' }
            $format='KOM V.0.2'
            for ($i=0;$i -lt $count;$i++) {
                $entry=$reader.ReadBytes(72)
                if ($entry.Length -ne 72) { throw 'Indice KOM incompleto.' }
                $name=[Text.Encoding]::ASCII.GetString($entry,0,60).Split([char]0)[0]
                $extension=[IO.Path]::GetExtension($name).ToLowerInvariant()
                if ($extension -in $extensions) {
                    $rows.Add([pscustomobject]@{Arquivo=$relative;Conteudo=$name;Tipo=$extension;Tamanho=[BitConverter]::ToUInt32($entry,60);Formato=$format})
                }
            }
        }
        $rows.Add([pscustomobject]@{Arquivo=$relative;Conteudo='';Tipo='.kom';Tamanho=$file.Length;Formato=$format})
    } catch {
        $rows.Add([pscustomobject]@{Arquivo=$relative;Conteudo='';Tipo='.kom';Tamanho=$file.Length;Formato='Nao foi possivel ler o indice'})
    } finally {
        if ($reader) { $reader.Dispose() } elseif ($stream) { $stream.Dispose() }
    }
    if (($komCount % 25) -eq 0) { Write-Host "Arquivos KOM analisados: $komCount" }
}
$parent=Split-Path -Parent $Saida
if ($parent -and !(Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
$rows | Export-Csv -LiteralPath $Saida -NoTypeInformation -Encoding UTF8
Write-Host "RELATORIO SALVO: $Saida" -ForegroundColor Green
Write-Host "Arquivos KOM analisados: $komCount"
Write-Host "Entradas P3M: $(@($rows | Where-Object Tipo -eq '.p3m').Count)"
Write-Host 'O cliente foi apenas lido. Nenhum arquivo foi extraido ou alterado.'
