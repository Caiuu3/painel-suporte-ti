<#
    Testes do PainelSuporteTI.cmd. Rode com o Windows PowerShell 5.1:
        powershell -NoProfile -ExecutionPolicy Bypass -File tests\Testar-Painel.ps1
    Não altera a máquina: carrega as funções sem abrir o menu e grava só numa pasta temporária.
#>
$ErrorActionPreference = 'Stop'
$arquivo = Join-Path (Split-Path -Parent $PSScriptRoot) 'PainelSuporteTI.cmd'
$bytes   = [IO.File]::ReadAllBytes($arquivo)
$texto   = [IO.File]::ReadAllText($arquivo, [Text.Encoding]::UTF8)
$script:falhas = 0
function Testar([string]$Nome, [scriptblock]$Bloco) {
    try { $ok = [bool](& $Bloco) } catch { $ok = $false; $Nome += " ($($_.Exception.Message))" }
    if ($ok) { Write-Host "[ OK  ] $Nome" -ForegroundColor Green } else { Write-Host "[FALHA] $Nome" -ForegroundColor Red; $script:falhas++ }
}

Write-Host "PowerShell $($PSVersionTable.PSVersion)"
Testar 'Arquivo sem BOM (o BOM quebra a primeira linha do .cmd)' { -not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB) }
Testar 'Todas as quebras de linha em CRLF' { [regex]::Matches($texto, '(?<!\r)\n').Count -eq 0 }
$erros = $null; $tokens = $null
[void][Management.Automation.Language.Parser]::ParseInput($texto, [ref]$tokens, [ref]$erros)
Testar 'Sintaxe válida no PowerShell' { $erros.Count -eq 0 }

$tmp = Join-Path $env:TEMP ('painel-teste-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
$pdOriginal = $env:ProgramData

# ---- Parte em lote: a rotina de log do WinRE, extraída do arquivo ----
$rotina = [regex]::Match($texto, '(?ms)^:LOG\r\n.*?^exit /b 0\r\n').Value
$lote = "@echo off`r`nsetlocal EnableExtensions EnableDelayedExpansion`r`nset `"LOG=%~dp0w.log`"`r`nset `"PCNAME=PC1`"`r`n" +
        "call :LOG `"bcdboot -> codigo 5`"`r`ncall :LOG `"iniciada | Windows em C:`"`r`nexit /b 0`r`n" + $rotina
[IO.File]::WriteAllText("$tmp\log.cmd", $lote, [Text.Encoding]::ASCII)
Push-Location $tmp; & cmd.exe /c "$tmp\log.cmd"; Pop-Location
Testar 'WinRE: log grava mensagens com "->" e "|"' {
    $l = Get-Content "$tmp\w.log"
    @($l).Count -eq 2 -and $l[0] -match 'bcdboot -> codigo 5$' -and $l[1] -match 'iniciada \| Windows em C:$' -and -not (Test-Path "$tmp\codigo")
}

# ---- Parte em PowerShell: tudo antes do menu interativo ----
$corte = $texto.IndexOf('    $buf = $Host.UI.RawUI.BufferSize')
$corte = $texto.LastIndexOf('try {', $corte)
$f = $arquivo
try {
    $env:ProgramData = $tmp
    $ErrorActionPreference = 'Continue'
    . ([scriptblock]::Create($texto.Substring(0, $corte)))

    Testar 'Toda opção do menu tem função, e toda opção aparece numa seção' {
        $naSecao = @($Secoes | ForEach-Object { $_.I })
        -not (Compare-Object @($Acoes.Keys) $naSecao) -and -not ($Acoes.Values | Where-Object { $_[1] -isnot [scriptblock] })
    }
    Testar 'Invoke-Externo devolve só o código de saída' {
        $r = Invoke-Externo 'cmd.exe' @('/c', 'echo saida do programa& exit /b 3')
        $r -is [int] -and $r -eq 3
    }
    Testar 'Invoke-Captura devolve a saída' { (Invoke-Captura 'cmd.exe' '/c echo abc') -match 'abc' }
    Testar 'Invoke-Captura corta no tempo limite' { (Invoke-Captura 'ping.exe' '-n 20 127.0.0.1' 2) -match 'TEMPO ESGOTADO' }
    Testar 'Código de tela azul comum (0x1000007E = 0x7E)' { (Get-NomeStop 0x1000007E).Nome -eq 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED' }
    Testar 'Código de tela azul acima de 32 bits com sinal (0xC000021A)' { (Get-NomeStop ([Convert]::ToInt64('C000021A', 16))).Nome -eq 'WINLOGON_FATAL_ERROR' }
    Testar 'SMART: lista vazia quer dizer sem falha, não "indisponível"' {
        function Get-CimInstance { [pscustomobject]@{ PredictFailure = $false; InstanceName = 'disco0' } }
        $s = Get-SmartFalha
        $null -ne $s -and $s.Count -eq 0
    }
    Testar 'Remove-ConteudoPasta limpa a pasta sem seguir junção' {
        New-Item -ItemType Directory "$tmp\lixo\sub", "$tmp\fora" | Out-Null
        'x' | Set-Content "$tmp\fora\fica.txt"; 'x' | Set-Content "$tmp\lixo\sub\sai.txt"
        New-Item -ItemType Junction "$tmp\lixo\link" -Target "$tmp\fora" | Out-Null
        [void](Remove-ConteudoPasta "$tmp\lixo")
        (Test-Path "$tmp\fora\fica.txt") -and -not (Get-ChildItem "$tmp\lixo" -Force)
    }
    Testar 'Ficha do PC é montada' { (Get-InfoSistema)['Computador'] -eq $env:COMPUTERNAME }
} finally {
    try { Stop-Transcript | Out-Null } catch { }
    $env:ProgramData = $pdOriginal
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:falhas) { Write-Host "$($script:falhas) teste(s) falharam." -ForegroundColor Red; exit 1 }
Write-Host 'Todos os testes passaram.' -ForegroundColor Green
exit 0
