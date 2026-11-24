# Mide la API de producción desde donde esté conectada la PC (o el país del VPN).
#
#   powershell -ExecutionPolicy Bypass -File tool\region\medir_region.ps1 [-Etiqueta "Mexico"] [-Rondas 10]
#
# Para simular otro país: conectar ProtonVPN a ese país y correrlo de nuevo con otra
# etiqueta. Cada corrida agrega renglones a tool\region\resultados.csv.
#
# Qué mide cada renglón (curl -w):
#   dns      resolución del nombre
#   tcp      conexión TCP con el borde de Vercel (latencia de red pura, ~1 RTT)
#   tls      saludo TLS terminado
#   ttfb     primer byte de la respuesta (incluye la función en iad1 y la consulta a Neon)
#   total    respuesta completa
#   borde    POP de Vercel que atendió (x-vercel-id: "<borde>::<región de la función>")
param(
  [string]$Etiqueta = 'sin-etiqueta',
  [int]$Rondas = 10,
  [string]$Api = 'https://skonditbeats-backend.vercel.app'
)

$ErrorActionPreference = 'Stop'
$csv = Join-Path $PSScriptRoot 'resultados.csv'
if (-not (Test-Path $csv)) {
  'fecha,etiqueta,recurso,ronda,http,dns_ms,tcp_ms,tls_ms,ttfb_ms,total_ms,bytes,borde' | Out-File $csv -Encoding utf8
}

# Recursos que usa la app al abrir la tienda: salud, página de beats, paquetes y un audio.
$recursos = [ordered]@{
  'health'   = "$Api/health"
  'beats_20' = "$Api/api/beats?limit=20"
  'packs'    = "$Api/api/packs"
}
try {
  $beats = (Invoke-RestMethod "$Api/api/beats?limit=5").beats
  $audio = ($beats | Where-Object { $_.audio_url } | Select-Object -First 1).audio_url
  if ($audio) { $recursos['audio_mp3'] = $audio }
} catch { Write-Warning "No se pudo leer el catálogo: $_" }

$formato = '%{http_code},%{time_namelookup},%{time_connect},%{time_appconnect},%{time_starttransfer},%{time_total},%{size_download}'
$resumen = @()
foreach ($nombre in $recursos.Keys) {
  for ($i = 1; $i -le $Rondas; $i++) {
    $cab = [System.IO.Path]::GetTempFileName()
    # El audio solo los primeros 256 KB (lo que el reproductor pide para empezar).
    $rango = if ($nombre -eq 'audio_mp3') { @('-r', '0-262143') } else { @() }
    $w = & curl.exe -s -o NUL -D $cab @rango -w $formato $recursos[$nombre]
    $p = $w.Split(',')
    $borde = (Select-String -Path $cab -Pattern '^x-vercel-id:\s*(\S+)' | ForEach-Object { $_.Matches[0].Groups[1].Value.Split('::')[0] }) -join ''
    if (-not $borde) { $borde = (Select-String -Path $cab -Pattern '^(cf-ray|x-served-by):\s*(\S+)' | ForEach-Object { $_.Matches[0].Groups[2].Value }) -join '' }
    Remove-Item $cab
    $ms = { param($s) [math]::Round([double]::Parse($s, [Globalization.CultureInfo]::InvariantCulture) * 1000) }
    $fila = [pscustomobject]@{
      recurso = $nombre; ronda = $i; http = $p[0]
      dns = & $ms $p[1]; tcp = & $ms $p[2]; tls = & $ms $p[3]; ttfb = & $ms $p[4]; total = & $ms $p[5]
      bytes = $p[6]; borde = $borde
    }
    $resumen += $fila
    "$(Get-Date -Format s),$Etiqueta,$nombre,$i,$($fila.http),$($fila.dns),$($fila.tcp),$($fila.tls),$($fila.ttfb),$($fila.total),$($fila.bytes),$borde" |
      Out-File $csv -Append -Encoding utf8
  }
}

"`nResultados ($Etiqueta, $Rondas rondas; mediana en ms):"
$resumen | Group-Object recurso | ForEach-Object {
  $g = $_.Group
  $med = { param($c) ($g | ForEach-Object { $_.$c } | Sort-Object)[[math]::Floor($g.Count / 2)] }
  $ok = ($g | Where-Object { $_.http -match '^(200|206)$' }).Count
  [pscustomobject]@{
    recurso = $_.Name; ok = "$ok/$($g.Count)"; tcp = & $med 'tcp'; ttfb = & $med 'ttfb'; total = & $med 'total'
    max_total = ($g | Measure-Object total -Maximum).Maximum; KB = [math]::Round([double]$g[0].bytes / 1024, 1); borde = $g[0].borde
  }
} | Format-Table -AutoSize
