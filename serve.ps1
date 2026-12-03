param(
  [int]$Port = 8083,
  [switch]$NoOpen
)

$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath($PSScriptRoot)
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

$mime = @{
  '.html'     = 'text/html; charset=utf-8'
  '.js'       = 'text/javascript; charset=utf-8'
  '.mjs'      = 'text/javascript; charset=utf-8'
  '.css'      = 'text/css; charset=utf-8'
  '.json'     = 'application/json; charset=utf-8'
  '.md'       = 'text/plain; charset=utf-8'
  '.txt'      = 'text/plain; charset=utf-8'
  '.bat'      = 'text/plain; charset=utf-8'
  '.ps1'      = 'text/plain; charset=utf-8'
  '.sh'       = 'text/plain; charset=utf-8'
  '.png'      = 'image/png'
  '.jpg'      = 'image/jpeg'
  '.jpeg'     = 'image/jpeg'
  '.svg'      = 'image/svg+xml'
  '.ico'      = 'image/x-icon'
  '.woff2'    = 'font/woff2'
  '.mp3'      = 'audio/mpeg'
  '.glb'      = 'model/gltf-binary'
  '.gltf'     = 'model/gltf+json'
  '.wasm'     = 'application/wasm'
  '.data'     = 'application/octet-stream'
  '.tflite'   = 'application/octet-stream'
  '.binarypb' = 'application/octet-stream'
}

$activePort = 0
for ($candidate = $Port; $candidate -lt ($Port + 15); $candidate++) {
  try {
    $probe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $candidate)
    $probe.Start()
    $probe.Stop()
    $activePort = $candidate
    break
  } catch {
    $activePort = 0
  }
}

if ($activePort -eq 0) {
  Write-Host "没有找到可用端口（已尝试 $Port - $($Port + 14)）。" -ForegroundColor Red
  exit 1
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $activePort)
$listener.Start()
$url = "http://127.0.0.1:$activePort/"

Write-Host ''
Write-Host '  极光圣诞 · 本地预览' -ForegroundColor DarkYellow
Write-Host "  地址：$url" -ForegroundColor Yellow
Write-Host '  停止：按 Ctrl+C，或直接关闭这个窗口' -ForegroundColor DarkGray
Write-Host ''

if (-not $NoOpen) {
  try { Start-Process $url } catch { Write-Host "请手动在浏览器打开：$url" }
}

function Send-Response {
  param(
    [System.Net.Sockets.NetworkStream]$Stream,
    [int]$Code,
    [string]$Text,
    [string]$Type,
    [byte[]]$Body,
    [switch]$HeadOnly
  )
  $length = 0
  if ($null -ne $Body) { $length = $Body.Length }
  $header = "HTTP/1.1 $Code $Text`r`nContent-Type: $Type`r`nContent-Length: $length`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
  $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
  $Stream.Write($headerBytes, 0, $headerBytes.Length)
  if (-not $HeadOnly -and $null -ne $Body -and $Body.Length -gt 0) {
    $Stream.Write($Body, 0, $Body.Length)
  }
  $Stream.Flush()
}

try {
  while ($true) {
    $client = $listener.AcceptTcpClient()
    $stream = $null
    try {
      $client.ReceiveTimeout = 5000
      $client.SendTimeout = 30000
      $stream = $client.GetStream()
      $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII, $false, 4096, $true)
      $requestLine = $reader.ReadLine()
      if ([string]::IsNullOrWhiteSpace($requestLine)) { continue }

      $headers = @{}
      while ($true) {
        $line = $reader.ReadLine()
        if ($null -eq $line -or $line -eq '') { break }
        $i = $line.IndexOf(':')
        if ($i -gt 0) {
          $headers[$line.Substring(0, $i).Trim().ToLowerInvariant()] = $line.Substring($i + 1).Trim()
        }
      }

      $parts = $requestLine -split ' '
      if ($parts.Length -lt 2) {
        Send-Response -Stream $stream -Code 400 -Text 'Bad Request' -Type 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Bad request'))
        continue
      }
      $method = $parts[0].ToUpperInvariant()
      $target = $parts[1]

      if ($method -ne 'GET' -and $method -ne 'HEAD') {
        Send-Response -Stream $stream -Code 405 -Text 'Method Not Allowed' -Type 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Method not allowed'))
        continue
      }

      if ($target.StartsWith('http://') -or $target.StartsWith('https://')) {
        $pathPart = ([System.Uri]::new($target)).AbsolutePath
      } else {
        $pathPart = $target.Split('?')[0]
      }
      $pathPart = [System.Uri]::UnescapeDataString($pathPart)
      if ([string]::IsNullOrWhiteSpace($pathPart) -or $pathPart -eq '/') {
        $pathPart = '/index.html'
      }

      $relative = $pathPart.TrimStart('/').Replace('/', [System.IO.Path]::DirectorySeparatorChar)
      $fullPath = [System.IO.Path]::GetFullPath((Join-Path $root $relative))
      $rootPrefix = $root.TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
      if (-not $fullPath.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        Send-Response -Stream $stream -Code 403 -Text 'Forbidden' -Type 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Forbidden'))
        continue
      }
      if (-not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
        Send-Response -Stream $stream -Code 404 -Text 'Not Found' -Type 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Not found'))
        continue
      }

      $extension = [System.IO.Path]::GetExtension($fullPath).ToLowerInvariant()
      $contentType = $mime[$extension]
      if ([string]::IsNullOrEmpty($contentType)) { $contentType = 'application/octet-stream' }
      $bytes = [System.IO.File]::ReadAllBytes($fullPath)
      Send-Response -Stream $stream -Code 200 -Text 'OK' -Type $contentType -Body $bytes -HeadOnly:($method -eq 'HEAD')
    } catch {
      # 单个请求出错不影响整体服务
    } finally {
      if ($client) { $client.Close() }
    }
  }
} finally {
  if ($listener) { try { $listener.Stop() } catch { } }
}
