<# :
@echo off
rem =====================================================================
rem  PAINEL DE SUPORTE DA TI (ARQUIVO UNICO)
rem  Windows ligado ...: pede administrador e roda o painel (PowerShell no fim deste arquivo).
rem  Windows sem boot .: no Prompt de Comando do WinRE rode  E:\PainelSuporteTI.cmd
rem                      (troque E: pela letra do pendrive) e abre o menu de recuperacao.
rem =====================================================================
if /i "%SystemDrive%"=="X:" goto :WINRE
where powershell.exe >nul 2>&1 || goto :WINRE
rem  O caminho vai por variavel de ambiente: assim funciona ate em pasta com apostrofo no nome.
set "PAINEL_ARQUIVO=%~f0"
rem  fltmc so responde para administrador (o "net session" falha se o servico Servidor estiver parado).
fltmc >nul 2>&1 || (powershell -NoProfile -Command "try { Start-Process -FilePath $env:PAINEL_ARQUIVO -Verb RunAs -ErrorAction Stop } catch { Write-Host 'E preciso aceitar o pedido de administrador (UAC).' -ForegroundColor Red; Start-Sleep 5 }" & exit /b)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f=$env:PAINEL_ARQUIVO; iex ([IO.File]::ReadAllText($f,[Text.Encoding]::UTF8))"
exit /b

rem =====================================================================
rem  RECUPERACAO OFFLINE (WinRE) - quando o Windows NAO da boot
rem   1. Reiniciar 3x durante o logo do Windows (ou boot pelo pendrive de
rem      instalacao) > Solucionar problemas > Opcoes avancadas > Prompt de Comando
rem   2. Descobrir a letra do pendrive:  dir D:\  dir E:\  dir F:\ ...
rem   3. Rodar:  E:\PainelSuporteTI.cmd   (troque E: pela letra certa)
rem =====================================================================
:WINRE
setlocal EnableExtensions EnableDelayedExpansion
title Recuperacao Offline - Suporte TI
color 1F
set "KIT=%~dp0"
set "LOGDIR=%KIT%Logs"
if not exist "%LOGDIR%" mkdir "%LOGDIR%" >nul 2>&1
set "LOG=%LOGDIR%\WinRE.log"
set "PCNAME=desconhecido"
set "WIN="

rem ---------- firmware (no WinRE: 1 = BIOS/Legacy, 2 = UEFI) ----------
set "FW=UEFI"
for /f "tokens=3" %%a in ('reg query HKLM\System\CurrentControlSet\Control /v PEFirmwareType 2^>nul ^| find "PEFirmwareType"') do (
    if "%%a"=="0x1" set "FW=BIOS"
)

call :DETECTAR

:MENU
cls
echo ============================================================
echo            RECUPERACAO OFFLINE - SUPORTE DA TI
echo ============================================================
echo  PC: %PCNAME%    Windows em: %WIN%    Firmware: %FW%
echo  Kit/pendrive: %~d0    Log: %LOG%
echo.
echo  --- BOOT ---
echo  [ 1] Reparo de boot automatico (RECOMENDADO)
echo  [ 2] bootrec /fixmbr      (regrava o MBR)
echo  [ 3] bootrec /fixboot     (regrava o setor de boot)
echo  [ 4] bootrec /scanos + /rebuildbcd  (reconstroi o BCD)
echo  [ 5] bcdboot - recriar arquivos de boot (%FW%)
echo.
echo  --- DISCO E SISTEMA ---
echo  [ 6] chkdsk /f  - corrigir erros do disco (rapido)
echo  [ 7] chkdsk /r  - setores defeituosos (DEMORADO)
echo  [ 8] SFC offline - reparar arquivos do sistema
echo  [ 9] DISM offline - reparar imagem do Windows
echo  [10] Desfazer atualizacao pendente (loop apos Windows Update)
echo.
echo  --- FERRAMENTAS ---
echo  [11] Listar discos e volumes
echo  [12] Desbloquear BitLocker
echo  [13] Trocar unidade do Windows / detectar de novo
echo  [14] Copiar arquivos (backup) - abre o Bloco de Notas
echo  [15] Ver log
echo.
echo  [ 0] Sair
echo.
set "OP="
set /p "OP=Escolha uma opcao: "
if "%OP%"=="0" goto SAIR
if "%OP%"=="1" goto AUTO
if "%OP%"=="2" goto FIXMBR
if "%OP%"=="3" goto FIXBOOT
if "%OP%"=="4" goto REBUILD
if "%OP%"=="5" goto BCDBOOT
if "%OP%"=="6" goto CHKF
if "%OP%"=="7" goto CHKR
if "%OP%"=="8" goto SFC
if "%OP%"=="9" goto DISM
if "%OP%"=="10" goto REVERT
if "%OP%"=="11" goto LISTAR
if "%OP%"=="12" goto BITLOCKER
if "%OP%"=="13" (call :DETECTAR & goto MENU)
if "%OP%"=="14" goto COPIAR
if "%OP%"=="15" goto VERLOG
goto MENU

rem =====================================================================
:AUTO
call :PRECISA_WIN || goto MENU
call :LOG "INICIO reparo de boot automatico (%FW%)"
if /i "%FW%"=="BIOS" (
    echo. & echo [1/3] bootrec /fixmbr
    bootrec /fixmbr
    echo. & echo [2/3] bootrec /fixboot
    bootrec /fixboot
    echo. & echo [3/3] bcdboot
    bcdboot %WIN%\Windows /f BIOS
    call :LOG "bcdboot BIOS -> codigo !errorlevel!"
) else (
    call :BCDBOOT_UEFI
)
echo.
echo Concluido. Feche esta janela e escolha "Continuar" para iniciar o Windows.
echo Se ainda nao der boot, tente a opcao 4 e depois a 6.
pause
goto MENU

:FIXMBR
call :LOG "bootrec /fixmbr"
bootrec /fixmbr
call :LOG "bootrec /fixmbr -> codigo %errorlevel%"
pause & goto MENU

:FIXBOOT
call :LOG "bootrec /fixboot"
bootrec /fixboot
call :LOG "bootrec /fixboot -> codigo %errorlevel%"
echo.
echo Obs: em PCs UEFI o "Acesso negado" no /fixboot e comum.
echo      Nesse caso use a opcao 5 (bcdboot), que e o metodo correto para UEFI.
pause & goto MENU

:REBUILD
call :LOG "bootrec /scanos + /rebuildbcd"
bootrec /scanos
echo.
echo Responda S (ou Y) quando perguntar se deseja adicionar a instalacao.
bootrec /rebuildbcd
call :LOG "bootrec /rebuildbcd -> codigo %errorlevel%"
pause & goto MENU

:BCDBOOT
call :PRECISA_WIN || goto MENU
if /i "%FW%"=="BIOS" (
    call :LOG "bcdboot %WIN%\Windows /f BIOS"
    bcdboot %WIN%\Windows /f BIOS
    call :LOG "bcdboot -> codigo !errorlevel!"
) else (
    call :BCDBOOT_UEFI
)
pause & goto MENU

:CHKF
call :PRECISA_WIN || goto MENU
call :LOG "chkdsk %WIN% /f"
chkdsk %WIN% /f
call :LOG "chkdsk %WIN% /f -> codigo %errorlevel%"
pause & goto MENU

:CHKR
call :PRECISA_WIN || goto MENU
echo ATENCAO: em HD pode levar de 1 a 4 horas. Nao desligue o PC.
call :CONFIRMA || goto MENU
call :LOG "chkdsk %WIN% /r"
chkdsk %WIN% /r
call :LOG "chkdsk %WIN% /r -> codigo %errorlevel%"
pause & goto MENU

:SFC
call :PRECISA_WIN || goto MENU
echo Verificando arquivos do sistema em %WIN%\Windows (10 a 30 min)...
call :LOG "sfc offline em %WIN%"
sfc /scannow /offbootdir=%WIN%\ /offwindir=%WIN%\Windows
call :LOG "sfc offline -> codigo %errorlevel%"
pause & goto MENU

:DISM
call :PRECISA_WIN || goto MENU
set "SCR=%WIN%\Scratch_TI"
if not exist "%SCR%" mkdir "%SCR%" >nul 2>&1
set "FONTE="
rem Coloque um install.wim ou install.esd (da ISO do Windows) em Fontes\ no pendrive
if exist "%KIT%Fontes\install.wim" set "FONTE=WIM:%KIT%Fontes\install.wim"
if exist "%KIT%Fontes\install.esd" set "FONTE=ESD:%KIT%Fontes\install.esd"
if defined FONTE (
    echo Fonte encontrada no pendrive. Edicoes disponiveis:
    for /f "tokens=1,* delims=:" %%a in ("!FONTE!") do dism /Get-WimInfo /WimFile:"%%b"
    set "IDX=1"
    set /p "IDX=Indice da MESMA edicao instalada no PC (ex: Pro) [1]: "
    call :LOG "DISM offline RestoreHealth com fonte !FONTE!:!IDX!"
    dism /Image:%WIN%\ /Cleanup-Image /RestoreHealth /Source:!FONTE!:!IDX! /LimitAccess /ScratchDir:"%SCR%"
) else (
    echo Sem install.wim/esd em %KIT%Fontes\ - usando o proprio repositorio do Windows.
    echo Se falhar, copie o install.wim/esd da ISO para a pasta Fontes do pendrive.
    call :LOG "DISM offline RestoreHealth sem fonte"
    dism /Image:%WIN%\ /Cleanup-Image /RestoreHealth /ScratchDir:"%SCR%"
)
call :LOG "DISM offline -> codigo %errorlevel%"
rd /s /q "%SCR%" >nul 2>&1
pause & goto MENU

:REVERT
call :PRECISA_WIN || goto MENU
echo Desfaz atualizacoes que ficaram pendentes e travam o boot.
call :CONFIRMA || goto MENU
set "SCR=%WIN%\Scratch_TI"
if not exist "%SCR%" mkdir "%SCR%" >nul 2>&1
call :LOG "DISM RevertPendingActions em %WIN%"
dism /Image:%WIN%\ /Cleanup-Image /RevertPendingActions /ScratchDir:"%SCR%"
call :LOG "RevertPendingActions -> codigo %errorlevel%"
if exist "%WIN%\Windows\WinSxS\pending.xml" (
    ren "%WIN%\Windows\WinSxS\pending.xml" pending.xml.bak >nul 2>&1
    call :LOG "pending.xml renomeado"
)
rd /s /q "%SCR%" >nul 2>&1
pause & goto MENU

:LISTAR
echo list disk> "%TEMP%\dp_ti.txt"
echo list volume>> "%TEMP%\dp_ti.txt"
diskpart /s "%TEMP%\dp_ti.txt"
del "%TEMP%\dp_ti.txt" >nul 2>&1
call :LOG "Discos e volumes listados"
pause & goto MENU

:BITLOCKER
manage-bde -status | find /i "Volume"
manage-bde -status | find /i "Bloqueado"
manage-bde -status | find /i "Locked"
echo.
set "BLV="
set /p "BLV=Letra do volume bloqueado (ex: C:) ou ENTER para voltar: "
if not defined BLV goto MENU
set "BLV=%BLV:~0,1%:"
echo A chave de recuperacao (48 digitos) fica em https://aka.ms/myrecoverykey
echo ou no Azure AD/Intune do usuario.
set "BLK="
set /p "BLK=Chave de recuperacao (com os tracos): "
manage-bde -unlock %BLV% -RecoveryPassword %BLK%
call :LOG "BitLocker unlock %BLV% -> codigo %errorlevel%"
call :DETECTAR
pause & goto MENU

:COPIAR
echo No Bloco de Notas: Arquivo ^> Abrir ^> Tipo "Todos os arquivos".
echo Clique com o botao direito em arquivos/pastas para Copiar e Colar no pendrive.
call :LOG "Backup manual via Bloco de Notas"
start notepad.exe
pause & goto MENU

:VERLOG
if exist "%LOG%" (type "%LOG%" | more) else (echo Ainda nao ha registros.)
pause & goto MENU

:SAIR
call :LOG "===== Recuperacao encerrada ====="
endlocal
exit /b 0

rem =====================================================================
rem  SUB-ROTINAS
rem =====================================================================
:DETECTAR
set "COUNT=0"
set "WIN="
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
    if exist "%%D:\Windows\System32\config\SYSTEM" (
        set /a COUNT+=1
        set "WIN!COUNT!=%%D:"
    )
)
if "%COUNT%"=="0" (
    echo.
    echo [AVISO] Nenhuma instalacao do Windows encontrada.
    echo     - Disco com BitLocker? Use a opcao 12.
    echo     - Disco nao reconhecido? Veja a opcao 11 ^(pode faltar driver RAID/NVMe^).
    set /p "WIN=Digite a letra manualmente (ex: D:) ou ENTER para continuar: "
    if defined WIN set "WIN=!WIN:~0,1!:"
    pause
    goto :NOMEPC
)
if "%COUNT%"=="1" (
    set "WIN=!WIN1!"
    goto :NOMEPC
)
echo.
echo Mais de uma instalacao do Windows encontrada:
for /l %%i in (1,1,%COUNT%) do echo   [%%i] !WIN%%i!\Windows
set "SEL=1"
set /p "SEL=Qual usar? [1]: "
set "WIN=!WIN%SEL%!"
if not defined WIN set "WIN=!WIN1!"

:NOMEPC
set "PCNAME=desconhecido"
if not defined WIN exit /b 0
reg load HKLM\OFFSYS_TI "%WIN%\Windows\System32\config\SYSTEM" >nul 2>&1
for /f "tokens=3" %%a in ('reg query "HKLM\OFFSYS_TI\ControlSet001\Control\ComputerName\ComputerName" /v ComputerName 2^>nul ^| find "REG_SZ"') do set "PCNAME=%%a"
reg unload HKLM\OFFSYS_TI >nul 2>&1
call :LOG "===== Recuperacao iniciada | Windows em %WIN% | firmware %FW% ====="
exit /b 0

:BCDBOOT_UEFI
rem Monta a particao EFI numa letra livre, recria o boot e desmonta
set "EFI="
for %%L in (Z Y W V U T S R Q P) do (
    if not defined EFI if not exist %%L:\ set "EFI=%%L:"
)
call :LOG "Montando particao EFI em %EFI%"
mountvol %EFI% /S
if errorlevel 1 (
    echo [AVISO] Nao foi possivel montar a particao EFI. Tentando modo ALL...
    bcdboot %WIN%\Windows /f ALL
    call :LOG "bcdboot ALL -> codigo !errorlevel!"
    exit /b 0
)
bcdboot %WIN%\Windows /s %EFI% /f UEFI
call :LOG "bcdboot UEFI em %EFI% -> codigo %errorlevel%"
mountvol %EFI% /D >nul 2>&1
exit /b 0

:PRECISA_WIN
if defined WIN if exist "%WIN%\Windows" exit /b 0
echo [AVISO] Unidade do Windows nao definida. Use a opcao 13.
pause
exit /b 1

:CONFIRMA
set "RESP="
set /p "RESP=Confirmar? (S/N): "
if /i "%RESP%"=="S" exit /b 0
exit /b 1

:LOG
rem  A mensagem sai por expansao atrasada: com %~1 direto no echo, "->" e "|" viravam comando
set "MSG=%~1"
>>"%LOG%" echo %date% %time:~0,8% [%PCNAME%] !MSG!
exit /b 0
#>
<#
    PAINEL DE SUPORTE DA TI  (ARQUIVO ÚNICO)

    Uso: copie SÓ este .cmd para a máquina (AnyDesk, pendrive, rede) e dê duplo clique.
      - Windows ligado ....: abre o painel (pede administrador).
      - Windows sem boot ..: no Prompt de Comando do WinRE rode  E:\PainelSuporteTI.cmd
                             (troque E: pela letra do pendrive) -> abre o menu de recuperação.

    Onde fica o que o painel grava (na máquina atendida):
      C:\ProgramData\<$NomePasta>\Logs\        histórico de ações + transcrição de cada sessão
      C:\ProgramData\<$NomePasta>\Inventario\  ficha do PC (opção 14)
      C:\ProgramData\<$NomePasta>\Coletas\     coletas de log (opção 25)
      C:\ProgramData\<$NomePasta>\Ferramentas\ Driver Booster etc. (também procura em Ferramentas\ ao lado do .cmd)

    Compatível com Windows 10/11 e Windows PowerShell 5.1.
#>

# ===================== CONFIGURAÇÃO =====================
$Titulo      = 'Painel de Suporte da TI'
$VersaoKit   = '2.1 (15/12/2026)'
$Empresa     = ''                  # aparece no topo do menu e nas coletas ('' = não mostra)
$NomePasta   = 'PainelSuporteTI'   # pasta criada em C:\ProgramData
$Dominio     = ''                  # '' = detecta sozinho se o PC estiver num domínio
$NetBIOS     = ''                  # '' = usa a primeira parte do nome do domínio
$ServidorDC  = ''                  # só aparece nas dicas da tela ('' = texto genérico)
$DiasRetencao = 90                 # transcrições e coletas mais velhas que isso são apagadas (0 = nunca)

# Pasta de rede que recebe as coletas de log e as fichas (cada PC numa subpasta com o nome dele).
# Tenta na ordem e usa a primeira que responder. Lista vazia = @() = fica só na máquina atendida.
# Exemplo: $PastaRedeTI = @('\\SERVIDOR\TI\Coletas')
$PastaRedeTI = @()

# ===================== FIM DA CONFIGURAÇÃO =====================

# ===================== BASE =====================
if (-not $Dominio) {
    try { $csIni = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop; if ($csIni.PartOfDomain) { $Dominio = [string]$csIni.Domain } } catch { }
}
if (-not $NetBIOS -and $Dominio) { $NetBIOS = $Dominio.Split('.')[0].ToUpper() }
if (-not $NomePasta)  { $NomePasta  = 'PainelSuporteTI' }
if (-not $ServidorDC) { $ServidorDC = 'servidor do domínio' }
$ArquivoKit = $f      # caminho deste .cmd (definido pelo cabeçalho)
$PastaKit   = if ($ArquivoKit) { Split-Path -Parent $ArquivoKit } else { (Get-Location).Path }
$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

$PC          = $env:COMPUTERNAME
$PastaBase   = Join-Path $env:ProgramData $NomePasta
$PastaLog    = Join-Path $PastaBase 'Logs'
$PastaInv    = Join-Path $PastaBase 'Inventario'
$PastaColeta = Join-Path $PastaBase 'Coletas'
$PastaTools  = Join-Path $PastaBase 'Ferramentas'
foreach ($d in @($PastaLog, $PastaInv, $PastaColeta, $PastaTools)) {
    New-Item -ItemType Directory -Force -Path $d -ErrorAction SilentlyContinue | Out-Null
}
# O painel roda como administrador e executa programas que achar em Ferramentas\. Por padrão, qualquer
# usuário pode criar arquivo dentro de ProgramData; aqui só SYSTEM e Administradores gravam.
& icacls.exe $PastaTools /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' 2>&1 | Out-Null

if ($DiasRetencao -gt 0) {
    $limite = (Get-Date).AddDays(-$DiasRetencao)
    Get-ChildItem -LiteralPath $PastaLog -Filter 'PainelSuporteTI_*.txt' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $limite } | Remove-Item -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $PastaColeta -Filter 'Coleta_*' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $limite } | Remove-Item -Force -ErrorAction SilentlyContinue
}
$LogHistorico = Join-Path $PastaLog "PainelSuporteTI_$PC.log"
$ArquivoLog   = Join-Path $PastaLog ('PainelSuporteTI_{0}_{1:yyyyMMdd-HHmmss}.txt' -f $PC, (Get-Date))
try { Start-Transcript -Path $ArquivoLog -ErrorAction Stop | Out-Null } catch { $ArquivoLog = $null }

# ---- USUÁRIO LOGADO x CONTA QUE ELEVOU ----
function Get-UsuarioLogado {
    $nome = $null
    try { $nome = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName } catch { }
    if (-not $nome) {
        try {
            $exp = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | Select-Object -First 1
            if ($exp) {
                $dono = Invoke-CimMethod -InputObject $exp -MethodName GetOwner -ErrorAction Stop
                if ($dono.User) { $nome = "$($dono.Domain)\$($dono.User)" }
            }
        } catch { }
    }
    if (-not $nome) { return $null }
    try {
        $sid    = (New-Object System.Security.Principal.NTAccount($nome)).Translate([System.Security.Principal.SecurityIdentifier]).Value
        $perfil = (Get-CimInstance Win32_UserProfile -Filter "SID='$sid'" -ErrorAction Stop).LocalPath
    } catch { return $null }
    if (-not $perfil) { return $null }
    [pscustomobject]@{
        Nome         = $nome
        SID          = $sid
        Perfil       = $perfil
        AppData      = Join-Path $perfil 'AppData\Roaming'
        LocalAppData = Join-Path $perfil 'AppData\Local'
        Temp         = Join-Path $perfil 'AppData\Local\Temp'
        Registro     = "Registry::HKEY_USERS\$sid"
        Fallback     = $false
    }
}
$ContaElevada  = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$UsuarioLogado = Get-UsuarioLogado
if (-not $UsuarioLogado) {
    $sidEl = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $p = [Environment]::GetEnvironmentVariable('USERPROFILE')
    $UsuarioLogado = [pscustomobject]@{
        Nome = $ContaElevada; SID = $sidEl; Perfil = $p
        AppData = Join-Path $p 'AppData\Roaming'; LocalAppData = Join-Path $p 'AppData\Local'
        Temp = Join-Path $p 'AppData\Local\Temp'; Registro = "Registry::HKEY_USERS\$sidEl"; Fallback = $true
    }
}

# ===================== LOG E TELA =====================
function Write-Log {
    param([string]$Mensagem, [ValidateSet('INFO','OK','AVISO','ERRO')][string]$Nivel = 'INFO')
    $linha = '{0} [{1,-5}] [{2}] {3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Nivel, $ContaElevada, $Mensagem
    try { Add-Content -LiteralPath $LogHistorico -Value $linha -Encoding UTF8 -ErrorAction Stop } catch { }
}
function Write-Titulo([string]$Texto) {
    Write-Host ''
    Write-Host ('=' * 64) -ForegroundColor DarkCyan
    Write-Host "  $Texto" -ForegroundColor Cyan
    Write-Host ('=' * 64) -ForegroundColor DarkCyan
}
function Write-Parte([string]$Texto) { Write-Host ''; Write-Host "=== $Texto ===" -ForegroundColor Cyan }
function Write-Ok([string]$Texto)    { Write-Host "  [OK] $Texto" -ForegroundColor Green }
function Write-Aviso([string]$Texto) { Write-Host "  [!]  $Texto" -ForegroundColor Yellow }
function Write-Erro([string]$Texto)  { Write-Host "  [X]  $Texto" -ForegroundColor Red }
function Write-Info([string]$Texto)  { Write-Host "  $Texto" -ForegroundColor DarkGray }

function Confirm-Acao([string]$Pergunta) {
    do { $r = (Read-Host "  $Pergunta (S/N)").Trim().ToUpper() } while ($r -notin 'S', 'N')
    return ($r -eq 'S')
}
function Pausar { Write-Host ''; [void](Read-Host '  Pressione ENTER para voltar ao menu') }

function Get-CredencialAdmin([string]$Motivo = 'um ADMINISTRADOR do domínio') {
    try { return Get-Credential -UserName "$NetBIOS\" -Message "Usuário e senha de $Motivo ($NetBIOS\usuario)" }
    catch { return $null }
}

# ---- Verificações com [ OK ]/[FALHA] e resumo (zeradas a cada opção) ----
$Resultados = New-Object System.Collections.Generic.List[object]
function Add-Resultado([string]$Nome, [bool]$Ok, [string]$Detalhe, [string]$Dica) {
    $Resultados.Add([pscustomobject]@{ Teste = $Nome; OK = $Ok; Detalhe = $Detalhe; Dica = $Dica })
    if ($Ok) { Write-Host ("  [ OK  ] {0}  {1}" -f $Nome, $Detalhe) -ForegroundColor Green }
    else     { Write-Host ("  [FALHA] {0}  {1}" -f $Nome, $Detalhe) -ForegroundColor Red }
    Write-Log ("Verificação: {0} = {1} {2}" -f $Nome, $(if ($Ok) { 'OK' } else { 'FALHA' }), $Detalhe) $(if ($Ok) { 'OK' } else { 'AVISO' })
}
function Show-Resumo {
    $falhas = @($Resultados | Where-Object { -not $_.OK })
    Write-Host ''
    if ($falhas.Count -eq 0) {
        Write-Host '==============================================' -ForegroundColor Green
        Write-Host '   TUDO CERTO!'                                  -ForegroundColor Green
        Write-Host '==============================================' -ForegroundColor Green
    } else {
        Write-Host '==============================================' -ForegroundColor Red
        Write-Host "   ATENÇÃO: $($falhas.Count) verificação(ões) com problema" -ForegroundColor Red
        Write-Host '==============================================' -ForegroundColor Red
        foreach ($x in $falhas) {
            Write-Host ''
            Write-Host "  - $($x.Teste)  $($x.Detalhe)" -ForegroundColor Red
            Write-Host "    O que fazer: $($x.Dica)" -ForegroundColor Yellow
        }
    }
}

function Invoke-Acao {
    param([string]$Nome, [scriptblock]$Bloco)
    Clear-Host
    Write-Titulo $Nome
    Write-Log "INICIO: $Nome"
    $Resultados.Clear()
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        & $Bloco
        $sw.Stop()
        Write-Log ("FIM: {0} ({1:N0}s)" -f $Nome, $sw.Elapsed.TotalSeconds) 'OK'
    } catch {
        $sw.Stop()
        Write-Erro "Erro inesperado: $($_.Exception.Message)"
        Write-Log ("ERRO em {0}: {1}" -f $Nome, $_.Exception.Message) 'ERRO'
    }
    if ($Resultados.Count -gt 0) { Show-Resumo }
    Pausar
}

# Roda um executável mostrando a saída na tela (bom para DISM/SFC, que mostram progresso).
# Usa Start-Process para o programa escrever direto no console. Com "& $Exe", o texto entraria no
# retorno da função junto com o código: a tela ficava parada e as comparações com 0 davam errado.
function Invoke-Externo {
    param([string]$Exe, [string[]]$Argumentos)
    Write-Host "  > $Exe $($Argumentos -join ' ')" -ForegroundColor DarkGray
    try {
        $proc = Start-Process -FilePath $Exe -ArgumentList $Argumentos -NoNewWindow -PassThru -ErrorAction Stop
        $null = $proc.Handle      # sem isto o ExitCode pode vir vazio no PowerShell 5.1
        $proc.WaitForExit()
        $code = [int]$proc.ExitCode
    } catch {
        Write-Erro "Não foi possível executar ${Exe}: $($_.Exception.Message)"
        $code = -1
    }
    $nivel = if ($code -eq 0) { 'OK' } else { 'AVISO' }
    Write-Log "$Exe $($Argumentos -join ' ') -> código $code" $nivel
    return $code
}

# Roda um executável SEM mostrar, captura a saída e corta se passar do tempo limite.
function Invoke-Captura {
    param([string]$Exe, [string]$Argumentos = '', [int]$TimeoutSeg = 120)
    $tmpOut = [IO.Path]::GetTempFileName()
    $tmpErr = [IO.Path]::GetTempFileName()
    try {
        $sp = @{ FilePath = $Exe; NoNewWindow = $true; PassThru = $true; RedirectStandardOutput = $tmpOut; RedirectStandardError = $tmpErr; ErrorAction = 'Stop' }
        if ($Argumentos) { $sp.ArgumentList = $Argumentos }
        $proc = Start-Process @sp
        $null = $proc.Handle
        $extra = ''
        if (-not $proc.WaitForExit($TimeoutSeg * 1000)) {
            try { $proc.Kill() } catch { }
            Start-Sleep -Milliseconds 500
            $extra = "`r`n(TEMPO ESGOTADO após $TimeoutSeg s - saída parcial)"
        }
        $enc = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
        return ([IO.File]::ReadAllText($tmpOut, $enc) + [IO.File]::ReadAllText($tmpErr, $enc) + $extra)
    } catch {
        return "(não foi possível executar $Exe $Argumentos : $($_.Exception.Message))"
    } finally {
        Remove-Item -LiteralPath $tmpOut, $tmpErr -Force -ErrorAction SilentlyContinue
    }
}

# Agenda o chkdsk completo do C: e confere no registro se o Windows aceitou. $true = agendado.
function Set-ChkdskAgendado {
    # A confirmação do chkdsk depende do idioma (S = Sim / Y = Yes)
    $resp = if ([Globalization.CultureInfo]::InstalledUICulture.TwoLetterISOLanguageName -in 'pt', 'es', 'it') { 'S' } else { 'Y' }
    $resp | & chkdsk.exe C: /f /r | Out-Null
    $boot = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction SilentlyContinue).BootExecute
    $ok = [bool]($boot | Where-Object { $_ -match 'autochk\s+.*\\\?\?\\C:' })
    if ($ok) {
        Write-Ok 'Verificação completa agendada para o próximo reinício. Pode levar mais de 1 hora em HD; não desligue durante.'
        Write-Log 'chkdsk C: /f /r agendado para o próximo reinício' 'AVISO'
    } else {
        Write-Aviso 'Não consegui confirmar o agendamento. Rode "chkdsk C: /f /r" num Prompt de Comando e responda à pergunta.'
        Write-Log 'chkdsk C: /f /r: agendamento não confirmado' 'ERRO'
    }
    return $ok
}

function Get-EspacoLivreC {
    try { return [math]::Round((Get-PSDrive -Name C -ErrorAction Stop).Free / 1GB, 2) } catch { return 0 }
}

function Remove-ConteudoPasta([string]$Pasta, [int]$MaisVelhoQueDias = 0) {
    # Apaga o CONTEÚDO (não a pasta). Arquivos em uso são ignorados. Retorna bytes liberados.
    if (-not (Test-Path -LiteralPath $Pasta)) { return 0 }
    $antes = (Get-ChildItem -LiteralPath $Pasta -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    $itens = Get-ChildItem -LiteralPath $Pasta -Force -ErrorAction SilentlyContinue
    if ($MaisVelhoQueDias -gt 0) { $lim = (Get-Date).AddDays(-$MaisVelhoQueDias); $itens = $itens | Where-Object { $_.LastWriteTime -lt $lim } }
    $itens | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $depois = (Get-ChildItem -LiteralPath $Pasta -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    return [long]([long]$antes - [long]$depois)
}

function Find-Ferramenta([string[]]$Nomes, [string[]]$PastasExtras) {
    # Procura um executável em Ferramentas\ ao lado do .cmd, em ProgramData e em pastas extras
    $locais = @((Join-Path $PastaKit 'Ferramentas'), $PastaTools) + $PastasExtras | Where-Object { $_ -and (Test-Path $_) }
    foreach ($l in $locais) {
        foreach ($n in $Nomes) {
            $arq = Get-ChildItem -Path $l -Filter $n -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($arq) { return $arq.FullName }
        }
    }
    return $null
}

function Test-ReinicioPendente {
    $motivos = @()
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $motivos += 'Atualização do Windows (CBS)' }
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $motivos += 'Windows Update' }
    try {
        $pfro = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction Stop).PendingFileRenameOperations
        if ($pfro) { $motivos += 'Arquivos aguardando substituição' }
    } catch { }
    return $motivos
}

# ---- Disco: saúde física (reaproveitada nas opções 6, 24 e 25) ----
function Get-SaudeDiscos {
    $lista = @()
    try {
        foreach ($d in (Get-PhysicalDisk -ErrorAction Stop)) {
            $rel = $null
            try { $rel = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
            $lista += [pscustomobject]@{
                Id          = $d.DeviceId
                Nome        = $d.FriendlyName
                Tipo        = "$($d.MediaType) / $($d.BusType)"
                TamanhoGB   = [math]::Round($d.Size / 1GB, 0)
                Saude       = [string]$d.HealthStatus
                Status      = ($d.OperationalStatus -join ', ')
                Temperatura = $(if ($rel) { $rel.Temperature } else { $null })
                Desgaste    = $(if ($rel) { $rel.Wear } else { $null })
                HorasLigado = $(if ($rel) { $rel.PowerOnHours } else { $null })
                ErrosLeitura = $(if ($rel) { $rel.ReadErrorsUncorrected } else { $null })
            }
        }
    } catch { }
    return $lista
}
function Get-SmartFalha {
    # Retorna os discos em que o SMART prevê falha (lista vazia = tudo bem); $null se SMART indisponível.
    # A vírgula no return é necessária: sem ela o PowerShell transforma lista vazia em $null.
    try {
        $smart = Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop
        return , @($smart | Where-Object PredictFailure | ForEach-Object InstanceName)
    } catch { return $null }
}

# ---- Copiar arquivos para a pasta de rede da TI (usa a conta elevada; se negar, pede credencial) ----
function Get-PastaRedeTI {
    # Primeira pasta da lista que responder (se o PC da TI estiver desligado, cada tentativa leva alguns segundos)
    foreach ($c in @($PastaRedeTI)) {
        try { if (Test-Path -LiteralPath $c -ErrorAction Stop) { return $c } } catch { }
    }
    return $null
}
function Send-ParaRedeTI {
    param([string[]]$Arquivos, [string]$SubPasta)
    if (@($PastaRedeTI).Count -eq 0) {
        Write-Info 'Nenhuma pasta de rede configurada ($PastaRedeTI no topo do script).'
        $raiz = (Read-Host '  Enviar para qual pasta de rede? [ENTER = deixar só nesta máquina]').Trim()
        if (-not $raiz) { return $null }
    } else {
        Write-Info 'Procurando a pasta da TI na rede...'
        $raiz = Get-PastaRedeTI
        if (-not $raiz) {
            $raiz = @($PastaRedeTI)[0]
            Write-Aviso "A pasta da TI não respondeu ($raiz). O PC/servidor está ligado e na rede? Esta conta tem acesso?"
        }
    }
    for ($tentativa = 1; $tentativa -le 3; $tentativa++) {
        $destino = Join-Path $raiz $SubPasta
        $driveTemp = $null
        try {
            if (-not (Test-Path -LiteralPath $raiz -ErrorAction Stop)) { throw "Pasta $raiz não encontrada ou sem acesso." }
            New-Item -ItemType Directory -Force -Path $destino -ErrorAction Stop | Out-Null
            foreach ($a in $Arquivos) { Copy-Item -LiteralPath $a -Destination $destino -Force -ErrorAction Stop }
            Write-Ok "Enviado para: $destino"
            Write-Log "Arquivos enviados para $destino" 'OK'
            return $destino
        } catch {
            Write-Aviso "Não consegui gravar em $raiz : $($_.Exception.Message)"
            Write-Log "Falha ao enviar para $raiz : $($_.Exception.Message)" 'AVISO'
        }
        Write-Host ''
        Write-Host '  [1] Tentar com outro usuário/senha (ex.: sua conta de TI)' -ForegroundColor White
        Write-Host '  [2] Digitar outra pasta de rede (ex.: \\SEU-PC\ColetasTI)' -ForegroundColor White
        Write-Host '  [ENTER] Desistir (o arquivo fica salvo só nesta máquina)' -ForegroundColor White
        $op = (Read-Host '  Opção').Trim()
        if ($op -eq '1') {
            $cred = Get-CredencialAdmin 'uma conta com acesso à pasta de rede da TI'
            if (-not $cred) { continue }
            try {
                $driveTemp = 'TIColeta' + (Get-Random -Maximum 9999)
                New-PSDrive -Name $driveTemp -PSProvider FileSystem -Root $raiz -Credential $cred -ErrorAction Stop | Out-Null
                $dst2 = Join-Path "$($driveTemp):" $SubPasta
                New-Item -ItemType Directory -Force -Path $dst2 -ErrorAction Stop | Out-Null
                foreach ($a in $Arquivos) { Copy-Item -LiteralPath $a -Destination $dst2 -Force -ErrorAction Stop }
                Write-Ok "Enviado para: $destino"
                Write-Log "Arquivos enviados para $destino (com credencial de $($cred.UserName))" 'OK'
                return $destino
            } catch {
                Write-Erro "Falhou com essa conta: $($_.Exception.Message)"
                if ($_.Exception.Message -match '1219') { Write-Info 'Erro 1219: já existe conexão com esse servidor usando outra conta. Tente pelo IP (ex.: \\192.168.0.10\...) na opção 2.' }
            } finally {
                if ($driveTemp) { Remove-PSDrive -Name $driveTemp -Force -ErrorAction SilentlyContinue }
            }
        } elseif ($op -eq '2') {
            $nova = (Read-Host '  Pasta de rede').Trim()
            if ($nova) { $raiz = $nova }
        } else { break }
    }
    return $null
}

# ===================== WINDOWS UPDATE (API oficial) =====================
function Get-WUSession {
    $s = New-Object -ComObject Microsoft.Update.Session
    $s.ClientApplicationID = 'PainelSuporteTI'
    return $s
}
function Install-WUAtualizacoes {
    param([ValidateSet('Software','Driver')][string]$Tipo)
    $sessao = Get-WUSession
    $busca  = $sessao.CreateUpdateSearcher()
    if ($Tipo -eq 'Driver') { $busca.ServerSelection = 2 }   # drivers: direto no Windows Update (WSUS raramente tem drivers)
    Write-Host "  Procurando atualizações ($Tipo)... isso pode levar alguns minutos." -ForegroundColor Gray
    try { $res = $busca.Search("IsInstalled=0 and IsHidden=0 and Type='$Tipo'") }
    catch {
        if ($Tipo -eq 'Driver') {
            Write-Aviso 'Windows Update online bloqueado por política; procurando no servidor padrão...'
            $busca = $sessao.CreateUpdateSearcher()
            $res = $busca.Search("IsInstalled=0 and IsHidden=0 and Type='$Tipo'")
        } else { throw }
    }
    $qtd = $res.Updates.Count
    Write-Log "Windows Update ($Tipo): $qtd pendente(s)"
    if ($qtd -eq 0) { Write-Ok 'Nenhuma atualização pendente.'; return 0 }

    Write-Host ''
    $i = 0
    foreach ($u in $res.Updates) {
        $i++
        Write-Host ("  {0,2}. {1}  ({2} MB)" -f $i, $u.Title, [math]::Round($u.MaxDownloadSize / 1MB, 1))
        Write-Log "  Pendente: $($u.Title)"
    }
    Write-Host ''
    if (@($res.Updates | Where-Object { $_.Title -match 'firmware|BIOS|UEFI' }).Count) {
        Write-Aviso 'Há atualização de FIRMWARE/BIOS na lista: deixe o notebook na tomada e não desligue durante a instalação.'
    }
    if (-not (Confirm-Acao "Baixar e instalar as $qtd atualização(ões) agora?")) { Write-Log 'Instalação cancelada pelo técnico' 'AVISO'; return $qtd }

    $col = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $res.Updates) {
        if (-not $u.EulaAccepted) { try { $u.AcceptEula() } catch { } }
        [void]$col.Add($u)
    }
    Write-Host '  Baixando...' -ForegroundColor Gray
    $dl = $sessao.CreateUpdateDownloader(); $dl.Updates = $col; [void]$dl.Download()
    Write-Host '  Instalando...' -ForegroundColor Gray
    $ins = $sessao.CreateUpdateInstaller(); $ins.Updates = $col
    $r = $ins.Install()
    $codigos = @{ 0='Não iniciado'; 1='Em andamento'; 2='Sucesso'; 3='Sucesso com erros'; 4='Falhou'; 5='Abortado' }
    for ($k = 0; $k -lt $col.Count; $k++) {
        $st = $codigos[[int]$r.GetUpdateResult($k).ResultCode]
        Write-Host ("  - {0}: {1}" -f $col.Item($k).Title, $st)
        Write-Log ("  Resultado: {0} -> {1}" -f $col.Item($k).Title, $st)
    }
    if ($r.RebootRequired) { Write-Aviso 'É necessário REINICIAR o computador para concluir.'; Write-Log 'Reinício necessário' 'AVISO' }
    else { Write-Ok 'Concluído.' }
    return 0
}

# ---- DISM + SFC (opção 3 e tela azul). Retorna o resultado para as verificações. ----
function Invoke-ReparoSistema {
    $inicio = Get-Date
    Write-Host "`n  [1/2] DISM - reparando a imagem do Windows (usa o Windows Update como fonte)..." -ForegroundColor Gray
    $cDism = Invoke-Externo 'dism.exe' @('/Online', '/Cleanup-Image', '/RestoreHealth')
    if ($cDism -ne 0) { Write-Aviso 'DISM retornou erro. Rode a opção 4 (reset do Windows Update) e tente de novo.' }
    Write-Host "`n  [2/2] SFC - verificando os arquivos do sistema..." -ForegroundColor Gray
    [void](Invoke-Externo 'sfc.exe' @('/scannow'))
    # O CBS.log é sempre em inglês: dá para contar o que o SFC fez nesta execução
    $reparados = 0; $semReparo = 0
    $cbs = "$env:SystemRoot\Logs\CBS\CBS.log"
    if (Test-Path $cbs) {
        $linhas = Select-String -LiteralPath $cbs -Pattern '\[SR\] (Cannot repair|Repaired|Repairing corrupted file)' -ErrorAction SilentlyContinue
        foreach ($l in $linhas) {
            if ($l.Line -match '^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})') {
                $dt = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd HH:mm:ss', $null)
                if ($dt -ge $inicio) {
                    if ($l.Line -match 'Cannot repair') { $semReparo++ } else { $reparados++ }
                    Write-Log "  SFC: $($l.Line.Trim())"
                }
            }
        }
    }
    [pscustomobject]@{ DismOk = ($cDism -eq 0); DismCodigo = $cDism; SfcReparados = $reparados; SfcSemReparo = $semReparo }
}

# ===================== 1. LIMPEZA DE TEMPORÁRIOS =====================
function Opcao-LimpezaTemp {
    $livreAntes = Get-EspacoLivreC
    $pastas = New-Object System.Collections.Generic.List[string]
    $pastas.Add("$env:SystemRoot\Temp")
    Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special -and $_.LocalPath } | ForEach-Object {
        $pf = $_.LocalPath
        $pastas.Add("$pf\AppData\Local\Temp")
        $pastas.Add("$pf\AppData\Local\Microsoft\Windows\INetCache")
        $pastas.Add("$pf\AppData\Local\Microsoft\Windows\WER")
        $pastas.Add("$pf\AppData\Local\CrashDumps")
    }
    $pastas.Add("$env:ProgramData\Microsoft\Windows\WER\ReportArchive")
    $pastas.Add("$env:ProgramData\Microsoft\Windows\WER\ReportQueue")

    $total = 0
    foreach ($p in ($pastas | Select-Object -Unique)) {
        if (Test-Path -LiteralPath $p) {
            $lib = Remove-ConteudoPasta $p
            $total += $lib
            if ($lib -gt 0) { Write-Host ("  {0,-70} {1,8:N1} MB" -f $p, ($lib / 1MB)) }
        }
    }
    Write-Host ''
    if (Confirm-Acao 'Esvaziar também a Lixeira de TODOS os usuários deste PC?') {
        Get-ChildItem 'C:\$Recycle.Bin' -Force -Directory -ErrorAction SilentlyContinue | ForEach-Object { $total += Remove-ConteudoPasta $_.FullName }
        Write-Ok 'Lixeira esvaziada.'
    }
    $livreDepois = Get-EspacoLivreC
    Write-Host ''
    Write-Ok ("Liberado aprox. {0:N1} MB. Espaço livre em C: {1} GB -> {2} GB" -f ($total / 1MB), $livreAntes, $livreDepois)
    Write-Log ("Temporários: {0:N1} MB liberados (C: {1} GB -> {2} GB)" -f ($total / 1MB), $livreAntes, $livreDepois)
}

# ===================== 2. LIMPEZA DE DISCO AVANÇADA =====================
function Opcao-LimpezaAvancada {
    $livreAntes = Get-EspacoLivreC
    Write-Aviso 'Esta rotina pode levar de 5 a 30 minutos dependendo do PC.'
    Write-Info  'Não apaga: pasta Downloads dos usuários, arquivos de "Restaurar o PC" nem minidumps de tela azul.'
    if (-not (Confirm-Acao 'Continuar?')) { Write-Log 'Cancelado pelo técnico' 'AVISO'; return }
    $manterWindowsOld = $false
    if (Test-Path 'C:\Windows.old') {
        Write-Aviso 'Existe uma pasta Windows.old (instalação anterior). Apagar impede voltar à versão anterior do Windows,'
        Write-Aviso 'e numa formatação por cima os arquivos antigos do usuário podem estar SÓ ali.'
        $manterWindowsOld = -not (Confirm-Acao 'Apagar a Windows.old?')
    }

    Write-Host "`n  [1/4] Limpando cache do Windows Update..." -ForegroundColor Gray
    Stop-Service wuauserv, bits -Force -ErrorAction SilentlyContinue
    $lib = Remove-ConteudoPasta "$env:SystemRoot\SoftwareDistribution\Download"
    Start-Service bits, wuauserv -ErrorAction SilentlyContinue
    Write-Ok ("Cache do Windows Update: {0:N1} MB" -f ($lib / 1MB))

    Write-Host "`n  [2/4] Limpeza de Disco do Windows (cleanmgr)..." -ForegroundColor Gray
    # Categorias que NÃO podem ser limpas: Downloads do usuário, mídia do "Restaurar o PC" e evidências de tela azul
    $proibidas = @('DownloadsFolder', 'Windows ESD installation files', 'System error memory dump files', 'System error minidump files')
    if ($manterWindowsOld) { $proibidas += 'Previous Installations' }
    $chave = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    Get-ChildItem $chave -ErrorAction SilentlyContinue | ForEach-Object {
        $valor = if ($proibidas -contains $_.PSChildName) { 0 } else { 2 }
        New-ItemProperty -Path $_.PSPath -Name 'StateFlags0099' -Value $valor -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null
    }
    $p = Start-Process cleanmgr.exe -ArgumentList '/sagerun:99' -PassThru -WindowStyle Minimized
    Write-Info 'Aguardando a Limpeza de Disco (até 30 min)...'
    if ($p.WaitForExit(1800000)) { Write-Ok 'Limpeza de Disco concluída.' }
    else { Write-Aviso 'cleanmgr passou de 30 min e continua rodando em segundo plano; seguindo adiante.' }

    Write-Host "`n  [3/4] Limpando componentes antigos do Windows (DISM)..." -ForegroundColor Gray
    [void](Invoke-Externo 'dism.exe' @('/Online', '/Cleanup-Image', '/StartComponentCleanup'))

    Write-Host "`n  [4/4] Limpando logs antigos (mais de 30 dias)..." -ForegroundColor Gray
    foreach ($p2 in @("$env:SystemRoot\Logs\CBS", "$env:SystemRoot\LiveKernelReports")) {
        if (Test-Path $p2) { [void](Remove-ConteudoPasta $p2 30) }
    }

    $livreDepois = Get-EspacoLivreC
    Write-Host ''
    Write-Ok "Espaço livre em C: $livreAntes GB -> $livreDepois GB"
    Write-Log "Limpeza avançada: C: $livreAntes GB -> $livreDepois GB"
}

# ===================== 3. REPARO COMPLETO (DISM + SFC) =====================
function Opcao-ReparoWindows {
    Write-Aviso 'DISM + SFC leva de 10 a 40 minutos. Não feche esta janela.'
    if (-not (Confirm-Acao 'Iniciar reparo?')) { Write-Log 'Cancelado pelo técnico' 'AVISO'; return }
    $r = Invoke-ReparoSistema
    Write-Parte 'Verificações'
    Add-Resultado 'Imagem do Windows (DISM)' $r.DismOk "código $($r.DismCodigo)" 'Rode a opção 4 (reset do Windows Update) e repita. Persistindo, use o DISM com ISO (menu WinRE, opção 9).'
    Add-Resultado 'Arquivos do sistema (SFC)' ($r.SfcSemReparo -eq 0) "reparados: $($r.SfcReparados)  sem reparo: $($r.SfcSemReparo)" 'Reinicie e rode esta opção de novo. Se continuar, os detalhes estão em C:\Windows\Logs\CBS\CBS.log (ou gere a coleta, opção 25).'
    if ($r.SfcReparados -gt 0) { Write-Aviso 'Houve correções: REINICIE o computador.' }
}

# ===================== 4. RESET DO WINDOWS UPDATE =====================
function Opcao-ResetWU {
    if (-not (Confirm-Acao 'Resetar os componentes do Windows Update?')) { Write-Log 'Cancelado pelo técnico' 'AVISO'; return }
    $svcs = 'wuauserv', 'bits', 'cryptsvc', 'msiserver', 'usosvc', 'dosvc'
    Write-Host '  Parando serviços...' -ForegroundColor Gray
    foreach ($s in $svcs) { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue }
    for ($i = 0; $i -lt 15 -and (Get-Service wuauserv, bits, cryptsvc -ErrorAction SilentlyContinue | Where-Object Status -ne 'Stopped'); $i++) { Start-Sleep -Seconds 1 }

    $ts = Get-Date -Format 'yyyyMMddHHmmss'
    foreach ($p in @("$env:SystemRoot\SoftwareDistribution", "$env:SystemRoot\System32\catroot2")) {
        if (Test-Path -LiteralPath $p) {
            # Rename-Item no PS 5.1 aceita só o NOME novo, não o caminho completo
            $novo = (Split-Path $p -Leaf) + ".bak$ts"
            try { Rename-Item -LiteralPath $p -NewName $novo -ErrorAction Stop; Write-Ok "Renomeado: $p -> $novo" }
            catch { Write-Aviso "Não foi possível renomear $p ($($_.Exception.Message))" }
        }
    }
    # Remove backups antigos de resets anteriores (mantém o atual)
    Get-ChildItem "$env:SystemRoot" -Directory -Filter 'SoftwareDistribution.bak*' -ErrorAction SilentlyContinue | Where-Object Name -ne "SoftwareDistribution.bak$ts" |
        ForEach-Object { & cmd.exe /c "rd /s /q `"$($_.FullName)`"" 2>$null }
    Get-ChildItem "$env:SystemRoot\System32" -Directory -Filter 'catroot2.bak*' -ErrorAction SilentlyContinue | Where-Object Name -ne "catroot2.bak$ts" |
        ForEach-Object { & cmd.exe /c "rd /s /q `"$($_.FullName)`"" 2>$null }
    Remove-Item "$env:ProgramData\Microsoft\Network\Downloader\qmgr*.dat" -Force -ErrorAction SilentlyContinue
    & bitsadmin.exe /reset /allusers 2>$null | Out-Null

    Write-Host '  Iniciando serviços...' -ForegroundColor Gray
    foreach ($s in @('cryptsvc', 'bits', 'wuauserv', 'usosvc')) { Start-Service -Name $s -ErrorAction SilentlyContinue }
    try { & UsoClient.exe StartScan 2>$null } catch { }
    Write-Parte 'Verificações'
    Add-Resultado 'Serviço Windows Update' ((Get-Service wuauserv).Status -eq 'Running') '' 'Reinicie o PC e rode esta opção de novo.'
    Add-Resultado 'Pasta SoftwareDistribution recriada' (Test-Path "$env:SystemRoot\SoftwareDistribution") '' 'Reinicie o PC; o Windows recria a pasta ao iniciar o serviço.'
    Write-Info 'Use a opção 18 para procurar atualizações.'
}

# ===================== 5. VERIFICAR DISCO C: =====================
function Opcao-ChkDsk {
    Write-Host '  Verificação online (sem reiniciar)...' -ForegroundColor Gray
    $c = Invoke-Externo 'chkdsk.exe' @('C:', '/scan')
    # chkdsk /scan: 0 = sem erros, 1 = erros corrigidos, 2/3 = precisa de verificação offline
    Add-Resultado 'Sistema de arquivos do C:' ($c -le 1) "código $c" 'Agende a verificação completa (pergunta abaixo) e reinicie.'
    Write-Host ''
    if (Confirm-Acao 'Agendar verificação COMPLETA (chkdsk /f /r) para o próximo reinício?') {
        [void](Set-ChkdskAgendado)
    }
}

# ===================== 6. SAÚDE DO DISCO =====================
function Opcao-SaudeDisco {
    foreach ($d in (Get-SaudeDiscos)) {
        $cor = if ($d.Saude -eq 'Healthy') { 'Green' } else { 'Red' }
        Write-Host ''
        Write-Host ("  Disco {0}: {1}" -f $d.Id, $d.Nome) -ForegroundColor White
        Write-Host ("    Tipo.........: {0}   Tamanho: {1} GB" -f $d.Tipo, $d.TamanhoGB)
        Write-Host ("    Saúde........: {0}   Status: {1}" -f $d.Saude, $d.Status) -ForegroundColor $cor
        if ($d.Temperatura)          { Write-Host ("    Temperatura..: {0} C" -f $d.Temperatura) }
        if ($null -ne $d.Desgaste)   { Write-Host ("    Desgaste SSD.: {0}%" -f $d.Desgaste) }
        if ($d.HorasLigado)          { Write-Host ("    Horas ligado.: {0:N0} h" -f $d.HorasLigado) }
        if ($null -ne $d.ErrosLeitura) { Write-Host ("    Erros de leitura não corrigidos: {0}" -f $d.ErrosLeitura) }
        Write-Log ("Disco {0} {1}: Saúde={2} Desgaste={3} Temp={4}" -f $d.Id, $d.Nome, $d.Saude, $d.Desgaste, $d.Temperatura)
        Add-Resultado "Saúde do disco $($d.Id) ($($d.Nome))" ($d.Saude -eq 'Healthy') $d.Saude 'FAÇA BACKUP dos dados do usuário e programe a troca do disco.'
    }
    $smart = Get-SmartFalha
    if ($null -eq $smart) { Write-Aviso 'SMART não disponível neste controlador.' }
    else { Add-Resultado 'SMART (previsão de falha)' ($smart.Count -eq 0) ($smart -join ', ') 'O disco vai falhar: FAÇA BACKUP AGORA e troque o disco.' }

    Write-Host "`n  Volumes:" -ForegroundColor White
    Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | ForEach-Object {
        $pct = if ($_.Size) { [math]::Round($_.SizeRemaining / $_.Size * 100, 0) } else { 0 }
        $cor = if ($pct -lt 10) { 'Red' } elseif ($pct -lt 20) { 'Yellow' } else { 'Gray' }
        Write-Host ("    {0}:  {1,8:N1} GB livres de {2,8:N1} GB ({3}%)  {4}" -f $_.DriveLetter, ($_.SizeRemaining / 1GB), ($_.Size / 1GB), $pct, $_.HealthStatus) -ForegroundColor $cor
    }
}

# ===================== 7. RESET DE REDE =====================
function Opcao-ResetRede {
    Write-Aviso 'A conexão vai cair por alguns segundos. Por acesso remoto a sessão CAI e só volta depois do reinício.'
    $fixos = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object {
        $_.NetAdapter.Status -eq 'Up' -and (Get-NetIPInterface -InterfaceIndex $_.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).Dhcp -eq 'Disabled'
    })
    if ($fixos.Count -gt 0) {
        Write-Aviso 'Este PC usa IP FIXO. O reset apaga essa configuração e ela precisa ser refeita à mão:'
        foreach ($x in $fixos) {
            Write-Info ("   {0}: IP {1}  gateway {2}  DNS {3}" -f $x.InterfaceAlias,
                (($x.IPv4Address | ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength)" }) -join ', '),
                (($x.IPv4DefaultGateway | ForEach-Object NextHop) -join ', '),
                (($x.DNSServer | Where-Object AddressFamily -eq 2 | ForEach-Object { $_.ServerAddresses }) -join ', '))
        }
    }
    if (-not (Confirm-Acao 'Resetar IP, Winsock e DNS?')) { Write-Log 'Cancelado pelo técnico' 'AVISO'; return }
    $copiaRede = Join-Path $PastaLog ('RedeAntesDoReset_{0}_{1:yyyyMMdd-HHmmss}.txt' -f $PC, (Get-Date))
    Invoke-Captura 'ipconfig.exe' '/all' 60 | Set-Content -LiteralPath $copiaRede -Encoding UTF8 -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $copiaRede) { Write-Info "Configuração atual salva em $copiaRede" }
    [void](Invoke-Externo 'ipconfig.exe' @('/flushdns'))
    [void](Invoke-Externo 'netsh.exe' @('winsock', 'reset'))
    [void](Invoke-Externo 'netsh.exe' @('int', 'ip', 'reset'))
    [void](Invoke-Externo 'netsh.exe' @('int', 'ipv6', 'reset'))
    [void](Invoke-Externo 'netsh.exe' @('winhttp', 'reset', 'proxy'))
    [void](Invoke-Externo 'ipconfig.exe' @('/release'))
    [void](Invoke-Externo 'ipconfig.exe' @('/renew'))
    [void](Invoke-Externo 'ipconfig.exe' @('/registerdns'))
    Write-Host ''
    Write-Ok 'Rede resetada. REINICIE o computador para concluir o reset do Winsock.'
    if (Confirm-Acao 'Reiniciar agora?') { Write-Log 'Reinício solicitado após reset de rede' 'AVISO'; Restart-Computer -Force }
}

# ===================== 8. INFORMAÇÕES DE REDE =====================
function Opcao-InfoRede {
    Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.NetAdapter.Status -eq 'Up' } | ForEach-Object {
        $a = $_.NetAdapter
        Write-Host ''
        Write-Host "  Adaptador: $($_.InterfaceAlias)  ($($a.InterfaceDescription))" -ForegroundColor White
        Write-Host ("    MAC......: {0}   Velocidade: {1}" -f $a.MacAddress, $a.LinkSpeed)
        Write-Host ("    IPv4.....: {0}" -f (($_.IPv4Address | ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength)" }) -join ', '))
        Write-Host ("    Gateway..: {0}" -f (($_.IPv4DefaultGateway | ForEach-Object NextHop) -join ', '))
        Write-Host ("    DNS......: {0}" -f (($_.DNSServer | Where-Object AddressFamily -eq 2 | ForEach-Object { $_.ServerAddresses }) -join ', '))
        $dhcp = (Get-NetIPInterface -InterfaceIndex $_.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).Dhcp
        Write-Host ("    DHCP.....: {0}" -f $dhcp)
        $perfil = Get-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -ErrorAction SilentlyContinue
        if ($perfil) { Write-Host ("    Perfil...: {0} ({1})" -f $perfil.NetworkCategory, $perfil.Name) }
    }
    $wifi = & netsh wlan show interfaces 2>$null | Select-String -Pattern '^\s+(SSID|Sinal|Signal)\s+:'
    if ($wifi) { Write-Host "`n  Wi-Fi:" -ForegroundColor White; $wifi | ForEach-Object { Write-Host "   $($_.Line.Trim())" } }
    try {
        $pub = Invoke-RestMethod -Uri 'https://api.ipify.org' -TimeoutSec 5
        Write-Host "`n  IP público: $pub" -ForegroundColor White
    } catch { Write-Aviso 'Sem acesso à internet para descobrir o IP público.' }
    Write-Log 'Informações de rede consultadas'
}

# ===================== 9. TESTES DE CONECTIVIDADE =====================
function Opcao-Conectividade {
    $gw = (Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1).IPv4DefaultGateway.NextHop
    $alvos = [ordered]@{}
    if ($gw) { $alvos["Gateway ($gw)"] = $gw }
    if ($Dominio) { $alvos["Domínio ($Dominio)"] = $Dominio }
    $alvos['DNS Google (8.8.8.8)']      = '8.8.8.8'
    $alvos['DNS Cloudflare (1.1.1.1)']  = '1.1.1.1'
    $alvos['google.com.br']             = 'google.com.br'
    $extra = (Read-Host '  Testar também um host/IP específico (servidor, sistema da empresa)? [ENTER = pular]').Trim()
    if ($extra) { $alvos[$extra] = $extra }

    Write-Host ''
    foreach ($k in $alvos.Keys) {
        $p = Test-Connection -ComputerName $alvos[$k] -Count 4 -ErrorAction SilentlyContinue
        if ($p) {
            $ms = [math]::Round(($p | Measure-Object -Property ResponseTime -Average).Average, 0)
            $perda = (4 - @($p).Count) * 25
            Add-Resultado "Ping $k" $true "$ms ms, perda $perda%" ''
        } else {
            Add-Resultado "Ping $k" $false 'sem resposta' $(if ($k -like 'Gateway*') { 'Problema na rede local: cabo, switch, Wi-Fi ou placa de rede.' } elseif ($k -like 'Domínio*') { 'PC não alcança o servidor: confira DNS (deve ser o do servidor) e a VPN/link da unidade.' } else { 'Sem saída para a internet: confira o link/roteador da unidade.' })
        }
    }
    try {
        Resolve-DnsName 'www.microsoft.com' -ErrorAction Stop -QuickTimeout | Out-Null
        Add-Resultado 'Resolução de DNS (internet)' $true '' ''
    } catch { Add-Resultado 'Resolução de DNS (internet)' $false '' 'Rode a opção 10; se persistir, confira o DNS da placa de rede (opção 8).' }
    $t = Test-NetConnection -ComputerName 'www.microsoft.com' -Port 443 -WarningAction SilentlyContinue
    Add-Resultado 'HTTPS (porta 443)' ([bool]$t.TcpTestSucceeded) '' 'Firewall/proxy bloqueando: confira o roteador/firewall da unidade.'
}

# ===================== 10. LIMPAR CACHE DNS =====================
function Opcao-FlushDNS {
    [void](Invoke-Externo 'ipconfig.exe' @('/flushdns'))
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    Write-Ok 'Cache DNS limpo.'
}

# ===================== 11. CONEXÕES DE REDE =====================
function Opcao-ConexoesRede { Start-Process 'ncpa.cpl'; Write-Ok 'Janela de Conexões de Rede aberta.' }

# ===================== 12. FILA DE IMPRESSÃO =====================
function Opcao-FilaImpressao {
    $pasta = "$env:SystemRoot\System32\spool\PRINTERS"
    $qtd = @(Get-ChildItem $pasta -File -ErrorAction SilentlyContinue).Count
    Write-Host "  Arquivos na fila: $qtd (serão descartados, de todos os usuários deste PC)" -ForegroundColor Gray
    if ($qtd -gt 0 -and -not (Confirm-Acao 'Descartar esses trabalhos e reiniciar o Spooler?')) { Write-Log 'Cancelado pelo técnico' 'AVISO'; return }
    Write-Host '  Parando o Spooler...' -ForegroundColor Gray
    Stop-Service -Name Spooler -Force -ErrorAction Stop
    for ($i = 0; $i -lt 15 -and (Get-Service Spooler).Status -ne 'Stopped'; $i++) { Start-Sleep -Seconds 1 }
    Get-ChildItem $pasta -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    Write-Host '  Iniciando o Spooler...' -ForegroundColor Gray
    Start-Service -Name Spooler -ErrorAction Stop
    $st = (Get-Service Spooler).Status
    Write-Log "Fila de impressão limpa: $qtd arquivo(s). Spooler=$st"
    Add-Resultado 'Spooler de impressão rodando' ($st -eq 'Running') "($qtd arquivo(s) removido(s))" 'Reinicie o PC. Se o Spooler cair de novo, um driver de impressora está corrompido: remova e reinstale a impressora.'
}

# ===================== 13. LISTAR IMPRESSORAS =====================
function Opcao-Impressoras {
    $imp = Get-Printer -ErrorAction SilentlyContinue
    if (-not $imp) { Write-Aviso 'Nenhuma impressora encontrada (ou Spooler parado).'; return }
    $padrao = (Get-CimInstance Win32_Printer -Filter 'Default=True' -ErrorAction SilentlyContinue).Name
    $imp | ForEach-Object {
        [pscustomobject]@{
            Padrao = if ($_.Name -eq $padrao) { '*' } else { '' }
            Nome   = $_.Name
            Status = $_.PrinterStatus
            Porta  = $_.PortName
            Driver = $_.DriverName
            Fila   = @(Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue).Count
        }
    } | Format-Table -AutoSize | Out-Host
    Write-Info '(A impressora padrão marcada é a da conta que elevou o painel; a do usuário pode ser outra.)'
    Write-Log "Impressoras listadas: $(@($imp).Count)"
}

# ===================== 14. INFORMAÇÕES DO SISTEMA =====================
function Get-InfoSistema {
    $os   = Get-CimInstance Win32_OperatingSystem
    $cs   = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $up   = (Get-Date) - $os.LastBootUpTime
    $disp = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).DisplayVersion
    $ip   = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254*' }).IPAddress -join ', '
    $av   = (Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue).displayName -join ', '
    [ordered]@{
        'Computador'      = $env:COMPUTERNAME
        'Domínio/Grupo'   = $cs.Domain
        'Usuário logado'  = $UsuarioLogado.Nome
        'Fabricante'      = $cs.Manufacturer
        'Modelo'          = $cs.Model
        'Número de série' = $bios.SerialNumber
        'Sistema'         = "$($os.Caption) $disp (build $($os.BuildNumber).$((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).UBR)) $($os.OSArchitecture)"
        'Instalado em'    = $os.InstallDate.ToString('dd/MM/yyyy')
        'Último boot'     = $os.LastBootUpTime.ToString('dd/MM/yyyy HH:mm')
        'Ligado há'       = '{0}d {1}h {2}min' -f $up.Days, $up.Hours, $up.Minutes
        'Processador'     = $cpu.Name.Trim()
        'Memória RAM'     = "$([math]::Round($cs.TotalPhysicalMemory / 1GB, 1)) GB (livre: $([math]::Round($os.FreePhysicalMemory / 1MB, 1)) GB)"
        'Disco C: livre'  = "$(Get-EspacoLivreC) GB"
        'IP(s)'           = $ip
        'Antivírus'       = $av
        'BIOS'            = "$($bios.Manufacturer) $($bios.SMBIOSBIOSVersion) ($(if ($bios.ReleaseDate) { $bios.ReleaseDate.ToString('dd/MM/yyyy') }))"
    }
}
function Opcao-InfoSistema {
    $info = Get-InfoSistema
    foreach ($k in $info.Keys) { Write-Host ("  {0,-17}: {1}" -f $k, $info[$k]) }
    $up = (Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    if ($up.Days -ge 7) { Write-Host ''; Write-Aviso "PC ligado há $($up.Days) dias sem reiniciar. Recomende um reinício." }
    $pend = Test-ReinicioPendente
    if ($pend) { Write-Aviso ("Reinício pendente: {0}" -f ($pend -join ', ')) }

    $arq = Join-Path $PastaInv "$PC.txt"
    try {
        $txt = @("Ficha gerada em $(Get-Date -Format 'dd/MM/yyyy HH:mm') por $ContaElevada", '')
        foreach ($k in $info.Keys) { $txt += ('{0,-17}: {1}' -f $k, $info[$k]) }
        $txt | Set-Content -LiteralPath $arq -Encoding UTF8 -ErrorAction Stop
        Write-Host ''; Write-Ok "Ficha salva em $arq"
        $redeTI = Get-PastaRedeTI
        if ($redeTI) {
            try {
                $dstInv = Join-Path $redeTI $PC
                New-Item -ItemType Directory -Force -Path $dstInv -ErrorAction Stop | Out-Null
                Copy-Item -LiteralPath $arq -Destination $dstInv -Force -ErrorAction Stop
                Write-Ok "Ficha copiada para $dstInv"
            } catch { Write-Info "Ficha não copiada para a rede: $($_.Exception.Message)" }
        }
    } catch { Write-Aviso "Não consegui salvar a ficha em ${arq}: $($_.Exception.Message)" }
    Write-Log "Info do sistema: $($info['Modelo']) / SN $($info['Número de série']) / $($info['Sistema'])"
}

# ===================== 15. MONITOR DE RECURSOS =====================
function Opcao-Monitor {
    $os  = Get-CimInstance Win32_OperatingSystem
    $cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
    $ramUso = [math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100, 0)
    Write-Host ("  CPU em uso: {0}%    RAM em uso: {1}%" -f $cpu, $ramUso) -ForegroundColor White
    Write-Log "Monitor: CPU ${cpu}% RAM ${ramUso}%"

    Write-Host "`n  Top 10 por MEMÓRIA:" -ForegroundColor White
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 |
        Format-Table @{n='Processo';e={$_.ProcessName}}, Id, @{n='RAM (MB)';e={[math]::Round($_.WorkingSet64/1MB,0)}}, @{n='CPU (s)';e={[math]::Round($_.CPU,0)}} -AutoSize | Out-Host

    Write-Host '  Top 10 por CPU (medindo 2 segundos)...' -ForegroundColor White
    $a = @{}; Get-Process | ForEach-Object { $a[$_.Id] = $_.CPU }
    Start-Sleep -Seconds 2
    $nucleos = [Environment]::ProcessorCount
    Get-Process | ForEach-Object {
        if ($a.ContainsKey($_.Id) -and $_.CPU) {
            [pscustomobject]@{ Processo = $_.ProcessName; Id = $_.Id; 'CPU %' = [math]::Round((($_.CPU - $a[$_.Id]) / 2 / $nucleos) * 100, 1) }
        }
    } | Sort-Object 'CPU %' -Descending | Select-Object -First 10 | Format-Table -AutoSize | Out-Host

    Write-Host '  [1] Abrir Gerenciador de Tarefas   [2] Abrir Monitor de Recursos   [3] Encerrar um processo   [ENTER] Voltar'
    switch (Read-Host '  Opção') {
        '1' { Start-Process taskmgr.exe }
        '2' { Start-Process resmon.exe }
        '3' {
            $alvo = Read-Host '  Id do processo a encerrar'
            if ($alvo -match '^\d+$') {
                $pr = Get-Process -Id $alvo -ErrorAction SilentlyContinue
                # Encerrar um destes derruba o Windows na hora (tela azul CRITICAL_PROCESS_DIED)
                $vitais = 'System', 'Idle', 'Registry', 'smss', 'csrss', 'wininit', 'winlogon', 'services', 'lsass', 'svchost'
                if (-not $pr) { Write-Aviso "Não há processo com Id $alvo." }
                elseif ($vitais -contains $pr.ProcessName) { Write-Aviso "$($pr.ProcessName) é um processo do Windows: encerrar derruba o PC ou seus serviços. Não vou encerrar." }
                elseif ((Confirm-Acao "Encerrar $($pr.ProcessName) (Id $alvo)?")) {
                    Stop-Process -Id $alvo -Force
                    Write-Ok 'Processo encerrado.'
                    Write-Log "Processo encerrado: $($pr.ProcessName) Id $alvo" 'AVISO'
                }
            }
        }
    }
}

# ===================== 16. DISPOSITIVOS COM ERRO =====================
$CodigosDispositivo = @{
    1='Não configurado corretamente'; 3='Driver corrompido'; 10='Não pode iniciar'; 12='Recursos insuficientes'
    14='Requer reinício'; 18='Reinstalar driver'; 19='Registro corrompido'; 22='Desabilitado'; 24='Ausente/não funciona'
    28='Driver não instalado'; 31='Não funciona corretamente'; 32='Driver desabilitado'; 39='Driver corrompido ou ausente'
    43='Dispositivo relatou problema'; 45='Desconectado'; 52='Assinatura do driver inválida'
}
function Get-DispositivosErro {
    @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction SilentlyContinue |
      Where-Object { $_.ConfigManagerErrorCode -ne 45 } | ForEach-Object {
        $c = [int]$_.ConfigManagerErrorCode
        [pscustomobject]@{
            Dispositivo = $_.Name
            Classe      = $_.PNPClass
            Codigo      = $c
            Problema    = if ($CodigosDispositivo.ContainsKey($c)) { $CodigosDispositivo[$c] } else { 'Ver Gerenciador de Dispositivos' }
        }
    })
}
function Opcao-DispositivosErro {
    $dev = @(Get-DispositivosErro)
    if ($dev.Count -eq 0) { Write-Ok 'Nenhum dispositivo com erro.'; Write-Log 'Dispositivos com erro: nenhum'; return }
    $dev | Format-Table -AutoSize -Wrap | Out-Host
    foreach ($d in $dev) { Write-Log "Dispositivo com erro: $($d.Dispositivo) (código $($d.Codigo))" 'AVISO' }
    Write-Host '  Dica: opção 17 (drivers via Windows Update) ou 19 (Driver Booster).'
    if (Confirm-Acao 'Abrir o Gerenciador de Dispositivos?') { Start-Process devmgmt.msc }
}

# ===================== 17/18. WINDOWS UPDATE =====================
function Opcao-Drivers { [void](Install-WUAtualizacoes -Tipo Driver) }
function Opcao-AtualizacoesWindows {
    [void](Install-WUAtualizacoes -Tipo Software)
    if (Confirm-Acao 'Abrir a tela do Windows Update?') { Start-Process 'ms-settings:windowsupdate' }
}

# ===================== 19. DRIVER BOOSTER =====================
function Opcao-DriverBooster {
    $exe = Find-Ferramenta @('DriverBooster.exe') @("${env:ProgramFiles(x86)}\IObit\Driver Booster", "$env:ProgramFiles\IObit\Driver Booster")
    if ($exe) { Write-Ok "Driver Booster encontrado: $exe"; Start-Process $exe; Write-Log "Driver Booster executado: $exe"; return }
    $setup = Find-Ferramenta @('driver_booster_setup*.exe') @()
    if (-not $setup) {
        Write-Aviso 'Driver Booster não encontrado no PC nem nas pastas Ferramentas.'
        if (-not (Confirm-Acao 'Baixar o instalador oficial (IObit)?')) { return }
        $setup = Join-Path $PastaTools 'driver_booster_setup.exe'
        try {
            Write-Host '  Baixando...' -ForegroundColor Gray
            Invoke-WebRequest -Uri 'https://cdn.iobit.com/dl/driver_booster_setup.exe' -OutFile $setup -UseBasicParsing -TimeoutSec 300
            Write-Ok "Baixado em $setup"
            Write-Log 'Driver Booster baixado do site oficial'
        } catch {
            Write-Erro "Falha no download: $($_.Exception.Message)"
            Write-Log "Falha no download do Driver Booster: $($_.Exception.Message)" 'ERRO'
            Start-Process 'https://www.iobit.com/pt/driver-booster.php'
            return
        }
    }
    # Vai rodar como administrador: só segue se a assinatura digital for válida e da IObit
    $ass = Get-AuthenticodeSignature -FilePath $setup
    if ($ass.Status -ne 'Valid' -or $ass.SignerCertificate.Subject -notmatch 'IObit') {
        Write-Erro "Assinatura digital inválida ou de outro fabricante ($($ass.Status)). Não vou executar: $setup"
        Write-Log "Driver Booster NÃO executado: assinatura $($ass.Status) em $setup" 'ERRO'
        return
    }
    Write-Aviso 'ATENÇÃO na instalação: DESMARQUE ofertas de outros programas (antivírus, navegadores etc.).'
    Start-Process $setup
    Write-Log "Instalador do Driver Booster executado: $setup"
}

# ===================== 20. PORTAL MICROSOFT 365 =====================
function Opcao-Portal365 {
    Write-Host '  [1] Login Microsoft 365 / Office na web   (www.office.com)'
    Write-Host '  [2] Minha conta - licenças e instalação   (portal.office.com/account)'
    Write-Host '  [3] Centro de administração M365          (admin.microsoft.com)'
    Write-Host '  [4] Licenças por usuário (admin)          (admin.microsoft.com - Usuários ativos)'
    Write-Host '  [5] Redefinir senha / MFA do usuário      (mysignins.microsoft.com)'
    $urls = @{
        '1' = 'https://www.office.com/login'
        '2' = 'https://portal.office.com/account/?ref=MeControl#installs'
        '3' = 'https://admin.microsoft.com'
        '4' = 'https://admin.microsoft.com/Adminportal/Home#/users'
        '5' = 'https://mysignins.microsoft.com/security-info'
    }
    $o = Read-Host '  Opção'
    if ($urls.ContainsKey($o)) { Start-Process $urls[$o]; Write-Log "Portal aberto: $($urls[$o])" }
}

# ===================== 21. OFFICE TOOL PLUS =====================
function Opcao-OfficeToolPlus {
    $exe = Find-Ferramenta @('Office Tool Plus.exe') @()
    if ($exe) { Write-Ok "Office Tool Plus encontrado: $exe"; Start-Process $exe; Write-Log "Office Tool Plus executado: $exe"; return }
    Write-Aviso 'Office Tool Plus não encontrado nas pastas Ferramentas.'
    Write-Host  "  Baixe a versão ""com runtime"" (x64), extraia em $PastaTools\Office Tool\ e rode esta opção de novo."
    Write-Log 'Office Tool Plus ausente - página oficial aberta' 'AVISO'
    Start-Process 'https://otp.landian.vip/pt-br/download.html'
    Start-Process explorer.exe $PastaTools
}

# ===================== 22. STATUS DA LICENÇA DO OFFICE =====================
function Opcao-LicencaOffice {
    $c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
    if ($c2r) {
        Write-Host '  Office Click-to-Run instalado:' -ForegroundColor White
        Write-Host ("    Produtos.....: {0}" -f $c2r.ProductReleaseIds)
        Write-Host ("    Versão.......: {0} ({1})" -f $c2r.VersionToReport, $c2r.Platform)
        $canal = switch -Wildcard ($c2r.CDNBaseUrl) {
            '*492350f6-3a01-4f97-b9c0-c7c6ddf67d60*' { 'Current (Mensal)' }
            '*55336b82-a18d-4dd6-b5f6-9e5095c314a6*' { 'Monthly Enterprise' }
            '*7ffbc6bf-bc32-4f92-8982-f9dd17fd3114*' { 'Semi-Annual Enterprise' }
            default { $c2r.CDNBaseUrl }
        }
        Write-Host ("    Canal........: {0}" -f $canal)
        Write-Log "Office C2R: $($c2r.ProductReleaseIds) v$($c2r.VersionToReport)"
    }
    $ospp = @("$env:ProgramFiles\Microsoft Office\Office16\OSPP.VBS", "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OSPP.VBS",
              "$env:ProgramFiles\Microsoft Office\Office15\OSPP.VBS", "${env:ProgramFiles(x86)}\Microsoft Office\Office15\OSPP.VBS") |
            Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $ospp -and -not $c2r) { Write-Aviso 'Office não encontrado neste PC.'; Write-Log 'Office não encontrado' 'AVISO'; return }
    if ($ospp) {
        Write-Host "`n  Licenças (ospp.vbs /dstatus):" -ForegroundColor White
        $saida = & cscript.exe //nologo "$ospp" /dstatus 2>&1
        $saida | Where-Object { $_ -match 'LICENSE NAME|LICENSE STATUS|ERROR CODE|Last 5 characters|REMAINING GRACE|---' } | ForEach-Object {
            $cor = if ($_ -match '---LICENSED---') { 'Green' } elseif ($_ -match 'NOTIFICATIONS|UNLICENSED|ERROR') { 'Red' } else { 'Gray' }
            Write-Host "    $($_.ToString().Trim())" -ForegroundColor $cor
        }
        ($saida | Where-Object { $_ -match 'LICENSE NAME|LICENSE STATUS' }) | ForEach-Object { Write-Log "  OSPP: $($_.ToString().Trim())" }
        if (-not ($saida -match 'LICENSE NAME')) { Write-Aviso 'Nenhuma licença por chave/volume. Em Microsoft 365 a licença é por usuário (login na conta).' }
    }
    # Microsoft 365: licença por usuário fica no perfil de quem está LOGADO (não da conta que elevou)
    $lic = Join-Path $UsuarioLogado.LocalAppData 'Microsoft\Office\Licenses'
    if (Test-Path $lic) {
        $n = @(Get-ChildItem $lic -Recurse -File -ErrorAction SilentlyContinue).Count
        Write-Host ''
        if ($n -gt 0) { Write-Ok "Microsoft 365 (licença por usuário) ativada para '$($UsuarioLogado.Nome)': $n token(s) encontrado(s)." }
        else { Write-Aviso "Nenhuma licença do Microsoft 365 ativada para '$($UsuarioLogado.Nome)': entre com a conta dele no Word ou Excel." }
        Write-Log "M365 vNext: $n token(s) para $($UsuarioLogado.Nome)"
    }
}

# ===================== 23. REGISTRO DE AÇÕES =====================
function Opcao-VerLog {
    if (-not (Test-Path $LogHistorico)) { Write-Aviso 'Ainda não há registros para este PC.'; return }
    Write-Host "  Arquivo: $LogHistorico`n" -ForegroundColor Gray
    Get-Content $LogHistorico -Tail 40 -Encoding UTF8 | ForEach-Object {
        $cor = if ($_ -match '\[ERRO') { 'Red' } elseif ($_ -match '\[AVISO') { 'Yellow' } elseif ($_ -match '\[OK') { 'Green' } else { 'Gray' }
        Write-Host "  $_" -ForegroundColor $cor
    }
    Write-Host ''
    Write-Host '  [1] Abrir log completo no Bloco de Notas   [2] Erros críticos do Windows (últimas 24h)   [3] Abrir pasta de logs   [ENTER] Voltar'
    switch (Read-Host '  Opção') {
        '1' { Start-Process notepad.exe $LogHistorico }
        '2' {
            Get-WinEvent -FilterHashtable @{ LogName = 'System','Application'; Level = 1,2; StartTime = (Get-Date).AddDays(-1) } -MaxEvents 25 -ErrorAction SilentlyContinue |
                Format-Table @{n='Data';e={$_.TimeCreated.ToString('dd/MM HH:mm')}}, @{n='Origem';e={$_.ProviderName}}, Id,
                             @{n='Mensagem';e={($_.Message -split "`n")[0]}} -AutoSize -Wrap | Out-Host
        }
        '3' { Start-Process explorer.exe $PastaLog }
    }
}

# ===================== 24. TELA AZUL (BSOD) =====================
# Códigos de parada mais comuns -> nome, categoria provável e explicação
$StopCodes = @{
    0x0A  = @('IRQL_NOT_LESS_OR_EQUAL', 'DRIVER', 'driver acessando memória indevida (às vezes RAM)')
    0x19  = @('BAD_POOL_HEADER', 'DRIVER', 'driver corrompendo memória; testar também a RAM')
    0x1A  = @('MEMORY_MANAGEMENT', 'RAM', 'muito associado a memória RAM com defeito')
    0x1E  = @('KMODE_EXCEPTION_NOT_HANDLED', 'DRIVER', 'driver com erro')
    0x24  = @('NTFS_FILE_SYSTEM', 'DISCO', 'sistema de arquivos/disco com problema')
    0x3B  = @('SYSTEM_SERVICE_EXCEPTION', 'DRIVER', 'driver ou arquivo do sistema (comum: vídeo, antivírus)')
    0x4E  = @('PFN_LIST_CORRUPT', 'RAM', 'memória RAM ou driver')
    0x50  = @('PAGE_FAULT_IN_NONPAGED_AREA', 'RAM', 'RAM, driver ou antivírus')
    0x7A  = @('KERNEL_DATA_INPAGE_ERROR', 'DISCO', 'falha lendo o disco (HD/SSD, cabo SATA) ou RAM')
    0x7B  = @('INACCESSIBLE_BOOT_DEVICE', 'DISCO', 'Windows não acessa o disco de boot (disco, controladora, modo SATA na BIOS)')
    0x7E  = @('SYSTEM_THREAD_EXCEPTION_NOT_HANDLED', 'DRIVER', 'driver com erro')
    0x7F  = @('UNEXPECTED_KERNEL_MODE_TRAP', 'HARDWARE', 'hardware (RAM/CPU/superaquecimento) ou driver')
    0x9F  = @('DRIVER_POWER_STATE_FAILURE', 'DRIVER', 'driver falhou ao suspender/retomar (rede, vídeo, USB)')
    0xA0  = @('INTERNAL_POWER_ERROR', 'DRIVER', 'gerenciamento de energia/hibernação')
    0xBE  = @('ATTEMPTED_WRITE_TO_READONLY_MEMORY', 'DRIVER', 'driver com erro')
    0xC2  = @('BAD_POOL_CALLER', 'DRIVER', 'driver com erro')
    0xC5  = @('DRIVER_CORRUPTED_EXPOOL', 'DRIVER', 'driver com erro')
    0xD1  = @('DRIVER_IRQL_NOT_LESS_OR_EQUAL', 'DRIVER', 'driver com erro (muito comum: rede/Wi-Fi, vídeo, antivírus)')
    0xEF  = @('CRITICAL_PROCESS_DIED', 'SISTEMA', 'processo crítico do Windows morreu: arquivos do sistema ou disco')
    0xF4  = @('CRITICAL_OBJECT_TERMINATION', 'DISCO', 'normalmente disco falhando ou cabo')
    0xFC  = @('ATTEMPTED_EXECUTE_OF_NOEXECUTE_MEMORY', 'DRIVER', 'driver ou RAM')
    0x101 = @('CLOCK_WATCHDOG_TIMEOUT', 'HARDWARE', 'processador travou: superaquecimento, BIOS desatualizada ou CPU')
    0x109 = @('CRITICAL_STRUCTURE_CORRUPTION', 'RAM', 'RAM ou driver corrompendo o kernel')
    0x116 = @('VIDEO_TDR_FAILURE', 'VIDEO', 'driver ou placa de vídeo')
    0x117 = @('VIDEO_TDR_TIMEOUT_DETECTED', 'VIDEO', 'driver ou placa de vídeo')
    0x119 = @('VIDEO_SCHEDULER_INTERNAL_ERROR', 'VIDEO', 'driver de vídeo')
    0x124 = @('WHEA_UNCORRECTABLE_ERROR', 'HARDWARE', 'erro de HARDWARE: CPU, RAM, placa-mãe, temperatura ou fonte')
    0x133 = @('DPC_WATCHDOG_VIOLATION', 'DRIVER', 'driver travado; comum: driver SATA/NVMe ou firmware do SSD')
    0x139 = @('KERNEL_SECURITY_CHECK_FAILURE', 'DRIVER', 'driver incompatível, RAM ou arquivos do sistema')
    0x13A = @('KERNEL_MODE_HEAP_CORRUPTION', 'DRIVER', 'driver com erro (comum: vídeo)')
    0x154 = @('UNEXPECTED_STORE_EXCEPTION', 'DISCO', 'disco (SSD/HD) com problema ou driver de armazenamento')
    0x1CA = @('SYNTHETIC_WATCHDOG_TIMEOUT', 'HARDWARE', 'sistema travou por completo (hardware/driver)')
}
function Get-NomeStop([int64]$Codigo) {
    $c = $Codigo
    if ($c -ge 0x10000000 -and $c -lt 0x20000000) { $c = $c -band 0xFFFF }   # 0x1000007E = 0x7E
    $hex = '0x{0:X}' -f $Codigo
    # Códigos 0xC00002xx não cabem em [int]; são tratados antes da tabela
    if ($c -gt [int]::MaxValue) {
        $altos = @{ '0xC000021A' = 'WINLOGON_FATAL_ERROR'; '0xC0000218' = 'REGISTRY_FILE_FAILURE'; '0xC0000221' = 'STATUS_IMAGE_CHECKSUM_MISMATCH' }
        if ($altos.ContainsKey($hex)) { return [pscustomobject]@{ Hex = $hex; Nome = $altos[$hex]; Categoria = 'SISTEMA'; Explicacao = 'arquivo do sistema ou do registro corrompido (ou disco falhando)' } }
        return [pscustomobject]@{ Hex = $hex; Nome = 'código menos comum'; Categoria = 'OUTRO'; Explicacao = "pesquise ""bug check $hex""" }
    }
    if ($StopCodes.ContainsKey([int]$c)) { $i = $StopCodes[[int]$c]; return [pscustomobject]@{ Hex = $hex; Nome = $i[0]; Categoria = $i[1]; Explicacao = $i[2] } }
    return [pscustomobject]@{ Hex = $hex; Nome = 'código menos comum'; Categoria = 'OUTRO'; Explicacao = "pesquise ""bug check $hex""" }
}

# Telas azuis registradas (evento 1001 do WER = tem código; Kernel-Power 41 = desligamento abrupto)
function Get-TelasAzuis([int]$Dias = 60) {
    $desde = (Get-Date).AddDays(-$Dias)
    $lista = New-Object System.Collections.Generic.List[object]
    $ev1001 = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $desde } -ErrorAction SilentlyContinue)
    foreach ($e in $ev1001) {
        $txt = [string]$e.Properties[0].Value
        if ($txt -match '0x([0-9a-fA-F]+)') {
            $s = Get-NomeStop ([Convert]::ToInt64($Matches[1], 16))
            $lista.Add([pscustomobject]@{ Data = $e.TimeCreated; Codigo = $s.Hex; Nome = $s.Nome; Categoria = $s.Categoria; Explicacao = $s.Explicacao; Detalhe = $txt; Dump = [string]$e.Properties[1].Value; Fonte = 'BugCheck' })
        }
    }
    $ev41 = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $desde } -ErrorAction SilentlyContinue)
    $abruptos = 0
    foreach ($e in $ev41) {
        $cod = [int64]$e.Properties[0].Value
        if ($cod -eq 0) { $abruptos++; continue }
        # Só conta se não houver o 1001 correspondente (mesma queda, até 10 min de diferença)
        $jaTem = $lista | Where-Object { [math]::Abs(($_.Data - $e.TimeCreated).TotalMinutes) -lt 10 }
        if (-not $jaTem) {
            $s = Get-NomeStop $cod
            $lista.Add([pscustomobject]@{ Data = $e.TimeCreated; Codigo = $s.Hex; Nome = $s.Nome; Categoria = $s.Categoria; Explicacao = $s.Explicacao; Detalhe = 'Kernel-Power 41'; Dump = ''; Fonte = 'KernelPower' })
        }
    }
    [pscustomobject]@{ Telas = @($lista | Sort-Object Data -Descending); DesligamentosAbruptos = $abruptos }
}

function Get-EventosHardware([int]$Dias = 30) {
    $desde = (Get-Date).AddDays(-$Dias)
    $whea = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $desde } -ErrorAction SilentlyContinue | Where-Object { $_.Level -le 3 })
    # Só discos INTERNOS: pendrive/HD USB com setor ruim gera centenas desses eventos e não tem a ver com a tela azul
    $internos = @(Get-Disk -ErrorAction SilentlyContinue | Where-Object { $_.BusType -notin 'USB', 'SD', 'MMC', 'File Backed Virtual' } | ForEach-Object { [string]$_.Number })
    $disco = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'disk'; Id = 7, 11, 51, 153; StartTime = $desde } -ErrorAction SilentlyContinue | Where-Object {
        $t = ((@($_.Properties | ForEach-Object { [string]$_.Value }) -join ' ') + ' ' + $_.Message)
        if ($internos.Count -eq 0) { return $true }
        if ($t -match '(?:Harddisk|Disco |Disk )(\d+)') { return ($internos -contains $Matches[1]) }
        return $true
    })
    $ntfs = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Ntfs'; Id = 55; StartTime = $desde } -ErrorAction SilentlyContinue | Where-Object { $_.Level -le 3 })
    $stor = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'stornvme', 'storahci', 'iaStorA', 'iaStorAC', 'iaStorAVC', 'atapi'; Id = 129, 11; StartTime = $desde } -ErrorAction SilentlyContinue)
    $mem = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results'; StartTime = (Get-Date).AddDays(-180) } -ErrorAction SilentlyContinue)
    [pscustomobject]@{ WHEA = $whea; Disco = @($disco + $ntfs + $stor); Memoria = $mem }
}

# Drivers/serviços de kernel instalados recentemente (suspeitos clássicos)
function Get-DriversRecentes([int]$Dias = 30) {
    $desde = (Get-Date).AddDays(-$Dias)
    $out = @()
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7045; StartTime = $desde } -ErrorAction SilentlyContinue | ForEach-Object {
        $img = [string]$_.Properties[1].Value
        if ($img -match '\.sys') { $out += [pscustomobject]@{ Data = $_.TimeCreated; Driver = [string]$_.Properties[0].Value; Arquivo = $img } }
    }
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-UserPnp'; Id = 20001; StartTime = $desde } -ErrorAction SilentlyContinue | ForEach-Object {
        $props = @($_.Properties | ForEach-Object { [string]$_.Value })
        $out += [pscustomobject]@{ Data = $_.TimeCreated; Driver = ($props | Where-Object { $_ -match '\.inf|oem\d+' } | Select-Object -First 1); Arquivo = ($props | Select-Object -First 2) -join ' | ' }
    }
    return @($out | Sort-Object Data -Descending)
}

# Análise do minidump com o depurador da Microsoft, SE estiver instalado (kd.exe/cdb.exe do Windows SDK/WinDbg)
function Find-Depurador {
    $cands = @(
        "${env:ProgramFiles(x86)}\Windows Kits\10\Debuggers\x64\kd.exe",
        "$env:ProgramFiles\Windows Kits\10\Debuggers\x64\kd.exe",
        "${env:ProgramFiles(x86)}\Windows Kits\10\Debuggers\x64\cdb.exe"
    )
    foreach ($c in $cands) { if (Test-Path -LiteralPath $c) { return $c } }
    $f2 = Find-Ferramenta @('kd.exe', 'cdb.exe') @()
    if ($f2) { return $f2 }
    try {
        $w = Get-ChildItem "$env:ProgramFiles\WindowsApps" -Directory -Filter 'Microsoft.WinDbg_*' -ErrorAction Stop | Sort-Object Name -Descending | Select-Object -First 1
        if ($w) { foreach ($n in @('amd64\kd.exe', 'amd64\cdb.exe')) { $p = Join-Path $w.FullName $n; if (Test-Path $p) { return $p } } }
    } catch { }
    return $null
}
function Invoke-AnaliseDump([string]$Dump, [string]$Depurador) {
    $simb = Join-Path $PastaBase 'Simbolos'
    New-Item -ItemType Directory -Force -Path $simb -ErrorAction SilentlyContinue | Out-Null
    $args2 = "-z `"$Dump`" -y `"srv*$simb*https://msdl.microsoft.com/download/symbols`" -c `"!analyze -v; q`""
    $txt = Invoke-Captura $Depurador $args2 300
    $chaves = 'BUGCHECK_CODE|BUGCHECK_STR|MODULE_NAME|IMAGE_NAME|FAILURE_BUCKET_ID|PROCESS_NAME|SYMBOL_NAME|DEFAULT_BUCKET_ID'
    $resumo = @(($txt -split "`r?`n") | Where-Object { $_ -match "^\s*($chaves):" } | Select-Object -Unique)
    [pscustomobject]@{ Completo = $txt; Resumo = $resumo }
}

function Opcao-TelaAzul {
    Write-Info 'Esta rotina: 1) lê o histórico de telas azuis, 2) checa hardware (disco, RAM, WHEA),'
    Write-Info '3) procura drivers suspeitos, 4) garante que a próxima tela azul gere o arquivo de análise,'
    Write-Info '5) executa os reparos (DISM, SFC, disco, drivers, inicialização rápida, teste de memória).'
    $categorias = @{}

    # ---------------- PARTE 1 ----------------
    Write-Parte 'PARTE 1 - Histórico de telas azuis (últimos 60 dias)'
    $h = Get-TelasAzuis 60
    if ($h.Telas.Count -eq 0) {
        Write-Ok 'Nenhuma tela azul registrada nos últimos 60 dias.'
        if ($h.DesligamentosAbruptos -eq 0) { Write-Info 'Se o usuário relata tela azul, o registro pode estar desativado (a PARTE 4 corrige isso).' }
    } else {
        Write-Host ("  {0} tela(s) azul(is) encontrada(s):" -f $h.Telas.Count) -ForegroundColor Yellow
        foreach ($t in ($h.Telas | Select-Object -First 15)) {
            Write-Host ("   {0:dd/MM/yyyy HH:mm}  {1,-11} {2,-38} -> {3}" -f $t.Data, $t.Codigo, $t.Nome, $t.Explicacao)
            $categorias[$t.Categoria] = 1 + [int]$categorias[$t.Categoria]
            Write-Log "Tela azul: $($t.Data.ToString('yyyy-MM-dd HH:mm')) $($t.Codigo) $($t.Nome)" 'AVISO'
        }
        $maisComum = $h.Telas | Group-Object Codigo | Sort-Object Count -Descending | Select-Object -First 1
        Write-Host ''
        Write-Host ("  Código mais frequente: {0} ({1}x)" -f $maisComum.Name, $maisComum.Count) -ForegroundColor White
    }
    if ($h.DesligamentosAbruptos -gt 0) {
        Write-Aviso ("{0} desligamento(s) abrupto(s) sem código (queda de energia, botão segurado ou travamento total)." -f $h.DesligamentosAbruptos)
    }
    $dumps = @(Get-ChildItem "$env:SystemRoot\Minidump" -Filter *.dmp -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    $memDmp = Get-Item "$env:SystemRoot\MEMORY.DMP" -ErrorAction SilentlyContinue
    Write-Info ("Minidumps em C:\Windows\Minidump: {0}{1}" -f $dumps.Count, $(if ($memDmp) { "   MEMORY.DMP: $([math]::Round($memDmp.Length/1MB)) MB de $($memDmp.LastWriteTime.ToString('dd/MM/yyyy'))" } else { '' }))

    # ---------------- PARTE 2 ----------------
    Write-Parte 'PARTE 2 - Saúde do hardware'
    $discos = Get-SaudeDiscos
    $smart  = Get-SmartFalha
    $hw     = Get-EventosHardware 30
    foreach ($d in $discos) {
        $extra = if ($null -ne $d.Desgaste) { " desgaste $($d.Desgaste)%" } else { '' }
        if ($d.Saude -eq 'Healthy') { Write-Ok "Disco $($d.Nome): $($d.Saude)$extra" } else { Write-Erro "Disco $($d.Nome): $($d.Saude)$extra"; $categorias['DISCO'] = 5 + [int]$categorias['DISCO'] }
    }
    if ($smart -and $smart.Count -gt 0) { Write-Erro 'SMART prevê FALHA de disco!'; $categorias['DISCO'] = 10 + [int]$categorias['DISCO'] }
    if ($hw.WHEA.Count -gt 0) { Write-Erro "$($hw.WHEA.Count) erro(s) de hardware WHEA nos últimos 30 dias (CPU/RAM/placa-mãe)."; $categorias['HARDWARE'] = 5 + [int]$categorias['HARDWARE'] }
    else { Write-Ok 'Nenhum erro de hardware (WHEA) em 30 dias.' }
    if ($hw.Disco.Count -gt 0) {
        Write-Erro "$($hw.Disco.Count) erro(s) de disco/controladora nos últimos 30 dias (setor ruim, reset, NTFS)."
        $hw.Disco | Group-Object ProviderName, Id | ForEach-Object { Write-Info ("   {0}  ({1}x)" -f $_.Name, $_.Count) }
        $categorias['DISCO'] = 3 + [int]$categorias['DISCO']
    } else { Write-Ok 'Nenhum erro de disco nos eventos em 30 dias.' }
    # Só vale o teste mais recente: um erro antigo pode ser de um pente que já foi trocado
    $ultimoTeste = $hw.Memoria | Where-Object { $_.Id -in 1101, 1102, 1201, 1202 } | Sort-Object TimeCreated -Descending | Select-Object -First 1
    $memErro = @($ultimoTeste | Where-Object { $_ -and $_.Level -le 2 })
    if (-not $ultimoTeste) { Write-Info 'Teste de memória do Windows nunca foi executado (ou há mais de 180 dias).' }
    elseif ($memErro.Count -gt 0) { Write-Erro 'O último teste de memória do Windows ENCONTROU ERROS: troque/teste os pentes de RAM.'; $categorias['RAM'] = 10 + [int]$categorias['RAM'] }
    else { Write-Ok ("Teste de memória do Windows sem erros ({0:dd/MM/yyyy})." -f $ultimoTeste.TimeCreated) }
    $livre = Get-EspacoLivreC
    if ($livre -lt 10) { Write-Aviso "Pouco espaço no C: ($livre GB). O Windows precisa de espaço para gravar o dump e atualizar." } else { Write-Ok "Espaço livre no C: $livre GB" }
    $devErro = @(Get-DispositivosErro)
    if ($devErro.Count -gt 0) {
        Write-Aviso "$($devErro.Count) dispositivo(s) com erro de driver:"
        $devErro | ForEach-Object { Write-Info ("   {0} (código {1}: {2})" -f $_.Dispositivo, $_.Codigo, $_.Problema) }
    } else { Write-Ok 'Nenhum dispositivo com erro de driver.' }

    # ---------------- PARTE 3 ----------------
    Write-Parte 'PARTE 3 - Drivers suspeitos'
    $recentes = @(Get-DriversRecentes 30)
    if ($recentes.Count -gt 0) {
        Write-Aviso 'Drivers instalados/atualizados nos últimos 30 dias (se as telas azuis começaram depois, são os primeiros suspeitos):'
        $recentes | Select-Object -First 15 | ForEach-Object { Write-Info ("   {0:dd/MM/yyyy HH:mm}  {1}  {2}" -f $_.Data, $_.Driver, $_.Arquivo) }
    } else { Write-Ok 'Nenhum driver novo nos últimos 30 dias.' }
    $suspeitoDump = $null
    if ($dumps.Count -gt 0) {
        $dbg = Find-Depurador
        if ($dbg) {
            Write-Host "  Analisando o minidump mais recente com o depurador da Microsoft (até 5 min, baixa símbolos)..." -ForegroundColor Gray
            $an = Invoke-AnaliseDump $dumps[0].FullName $dbg
            if ($an.Resumo.Count -gt 0) {
                $an.Resumo | ForEach-Object { Write-Host "   $($_.Trim())" -ForegroundColor White }
                $linhaMod = $an.Resumo | Where-Object { $_ -match '^\s*(IMAGE_NAME|MODULE_NAME):\s*(\S+)' } | Select-Object -First 1
                if ($linhaMod -and $linhaMod -match ':\s*(\S+)') { $suspeitoDump = $Matches[1] }
                $an.Completo | Set-Content -LiteralPath (Join-Path $PastaLog "AnaliseDump_$($dumps[0].BaseName).txt") -Encoding UTF8
                Write-Log "Análise do dump $($dumps[0].Name): $($an.Resumo -join ' | ')" 'AVISO'
            } else { Write-Aviso 'O depurador não retornou análise (sem internet para os símbolos?).' }
        } else {
            Write-Info 'Depurador (WinDbg/kd.exe) não instalado: sem análise automática do minidump.'
            Write-Info 'Os minidumps vão junto na coleta (opção 25) para análise no seu PC.'
        }
    }
    if ($suspeitoDump) { Write-Host "  Módulo apontado pelo dump: $suspeitoDump" -ForegroundColor Yellow }

    # ---------------- PARTE 4 ----------------
    Write-Parte 'PARTE 4 - Registro da próxima tela azul'
    $cc = 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl'
    $dumpCfg = (Get-ItemProperty $cc -ErrorAction SilentlyContinue)
    if ($null -eq $dumpCfg -or [int]$dumpCfg.CrashDumpEnabled -eq 0) {
        try {
            Set-ItemProperty $cc -Name CrashDumpEnabled -Value 3 -Type DWord -ErrorAction Stop
            Set-ItemProperty $cc -Name MinidumpDir -Value '%SystemRoot%\Minidump' -Type ExpandString -ErrorAction Stop
            Write-Ok 'Gravação de minidump estava DESATIVADA: ativada (minidump pequeno).'
            Write-Log 'CrashDumpEnabled ajustado para 3 (minidump)' 'AVISO'
        } catch { Write-Erro "Não consegui ativar o minidump: $($_.Exception.Message)" }
    } else { Write-Ok "Gravação de dump já está ativa (tipo $($dumpCfg.CrashDumpEnabled))." }
    $cs = Get-CimInstance Win32_ComputerSystem
    $pf = @(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue)
    $semPagefile = (-not $cs.AutomaticManagedPagefile) -and ($pf.Count -eq 0)
    if ($semPagefile) {
        Write-Aviso 'Arquivo de paginação DESATIVADO: o Windows não consegue gravar o dump e fica instável com pouca RAM.'
        if (Confirm-Acao 'Ativar o arquivo de paginação gerenciado pelo Windows (vale após reiniciar)?') {
            try { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true } -ErrorAction Stop; Write-Ok 'Arquivo de paginação automático ativado.'; $semPagefile = $false; Write-Log 'Pagefile automático ativado' 'AVISO' }
            catch { Write-Erro "Falhou: $($_.Exception.Message)" }
        }
    } else { Write-Ok 'Arquivo de paginação ativo.' }

    # ---------------- PARTE 5 ----------------
    Write-Parte 'PARTE 5 - Reparos'
    Write-Aviso 'Os reparos levam de 20 a 60 minutos (DISM + SFC + verificação de disco). Não feche a janela.'
    $rep = $null; $chk = $null; $fastDesligado = $false; $memAgendado = $false; $chkAgendado = $false
    if (Confirm-Acao 'Executar os reparos agora?') {
        Write-Host "`n  [1/5] Reparando arquivos do sistema (DISM + SFC)..." -ForegroundColor White
        $rep = Invoke-ReparoSistema

        Write-Host "`n  [2/5] Verificando o sistema de arquivos do C: (online, sem reiniciar)..." -ForegroundColor White
        $chk = Invoke-Externo 'chkdsk.exe' @('C:', '/scan')
        $discoSuspeito = ($chk -gt 1) -or ($hw.Disco.Count -gt 0) -or ($categorias['DISCO'] -gt 0)
        if ($discoSuspeito) {
            Write-Aviso 'Há sinais de problema no disco.'
            if (Confirm-Acao 'Agendar verificação completa do disco (chkdsk /f /r) para o próximo reinício? (pode levar mais de 1h em HD)') {
                $chkAgendado = Set-ChkdskAgendado
            }
        } else { Write-Ok 'Nenhum sinal de problema no disco.' }

        Write-Host "`n  [3/5] Inicialização rápida (causa comum de tela azul ao ligar/retomar)..." -ForegroundColor White
        $pw = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
        $hb = (Get-ItemProperty $pw -Name HiberbootEnabled -ErrorAction SilentlyContinue).HiberbootEnabled
        if ($hb -eq 1) {
            try { Set-ItemProperty $pw -Name HiberbootEnabled -Value 0 -Type DWord -ErrorAction Stop; $fastDesligado = $true; Write-Ok 'Inicialização rápida DESATIVADA (os drivers passam a carregar do zero a cada boot).'; Write-Log 'HiberbootEnabled=0 (tela azul)' 'AVISO' }
            catch { Write-Erro "Não consegui desativar: $($_.Exception.Message)" }
        } else { Write-Ok 'Inicialização rápida já está desativada.' }

        Write-Host "`n  [4/5] Drivers pelo Windows Update..." -ForegroundColor White
        try { [void](Install-WUAtualizacoes -Tipo Driver) } catch { Write-Aviso "Não foi possível consultar drivers no Windows Update: $($_.Exception.Message)" }

        Write-Host "`n  [5/5] Teste de memória RAM..." -ForegroundColor White
        $recomendaRam = ($categorias['RAM'] -gt 0) -or ($categorias['HARDWARE'] -gt 0) -or (-not $ultimoTeste)
        if ($recomendaRam) { Write-Aviso 'Recomendado: os códigos/eventos indicam possível problema de RAM, ou ela nunca foi testada.' }
        Write-Info 'O teste roda no próximo reinício, leva de 10 a 30 min e o resultado aparece depois do login.'
        if (Confirm-Acao 'Agendar o Diagnóstico de Memória do Windows para o próximo reinício?') {
            & bcdedit.exe /bootsequence '{memdiag}' 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { $memAgendado = $true; Write-Ok 'Teste de memória agendado para o próximo reinício.'; Write-Log 'memdiag agendado (bcdedit /bootsequence)' 'AVISO' }
            else { Write-Aviso 'Não consegui agendar pelo bcdedit; abrindo o Diagnóstico de Memória para agendar manualmente ("Verificar na próxima vez").'; Start-Process mdsched.exe }
        }
    } else { Write-Log 'Reparos da tela azul cancelados pelo técnico' 'AVISO' }

    # ---------------- PARTE 6 ----------------
    Write-Parte 'PARTE 6 - Verificações'
    $recentes7 = @($h.Telas | Where-Object { $_.Data -gt (Get-Date).AddDays(-7) })
    Add-Resultado 'Telas azuis nos últimos 7 dias' ($recentes7.Count -eq 0) "($($recentes7.Count))" 'Depois dos reparos e do reinício, acompanhe. Voltando, rode a coleta (opção 25) e analise o minidump.'
    foreach ($d in $discos) { Add-Resultado "Saúde do disco $($d.Nome)" ($d.Saude -eq 'Healthy') $d.Saude 'Faça backup e troque o disco.' }
    if ($null -ne $smart) { Add-Resultado 'SMART sem previsão de falha' ($smart.Count -eq 0) '' 'O disco vai falhar: FAÇA BACKUP AGORA e troque o disco.' }
    Add-Resultado 'Sem erros de disco/controladora (30 dias)' ($hw.Disco.Count -eq 0) "($($hw.Disco.Count) eventos)" 'Confira cabo SATA/encaixe do SSD; com SMART ok, atualize o firmware do SSD e o driver de armazenamento.'
    Add-Resultado 'Sem erros de hardware WHEA (30 dias)' ($hw.WHEA.Count -eq 0) "($($hw.WHEA.Count) eventos)" 'Hardware: limpe a poeira/ventoinha, confira temperatura, atualize a BIOS; persistindo, teste RAM e fonte.'
    Add-Resultado 'Último teste de memória sem erros' ($memErro.Count -eq 0) '' 'Troque ou teste os pentes de RAM um por vez.'
    Add-Resultado 'Gravação de minidump ativa' ([int](Get-ItemProperty $cc -ErrorAction SilentlyContinue).CrashDumpEnabled -ne 0) '' 'Ative em Sistema > Configurações avançadas > Inicialização e Recuperação.'
    Add-Resultado 'Arquivo de paginação ativo' (-not $semPagefile) '' 'Ative o arquivo de paginação automático (Sistema > Avançado > Desempenho > Memória virtual).'
    Add-Resultado 'Espaço livre no C: (mín. 10 GB)' ($livre -ge 10) "$livre GB" 'Rode as opções 1 e 2 (limpeza).'
    if ($rep) {
        Add-Resultado 'Imagem do Windows (DISM)' $rep.DismOk "código $($rep.DismCodigo)" 'Rode a opção 4 (reset do Windows Update) e repita; persistindo, DISM com ISO pelo WinRE.'
        Add-Resultado 'Arquivos do sistema (SFC)' ($rep.SfcSemReparo -eq 0) "reparados: $($rep.SfcReparados)  sem reparo: $($rep.SfcSemReparo)" 'Reinicie e rode de novo; persistindo, reparo in-place com a ISO do Windows (mantém arquivos e programas).'
        Add-Resultado 'Sistema de arquivos do C: (chkdsk)' ($chk -le 1) "código $chk" 'Reinicie para a verificação completa rodar (agendada acima).'
    }

    # Causa provável
    Write-Parte 'Causa provável'
    if ($categorias.Count -eq 0) {
        Write-Info 'Sem dados suficientes para apontar a causa (nenhuma tela azul registrada).'
    } else {
        $top = $categorias.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
        $txtCausa = @{
            'DRIVER'   = 'DRIVER. Atualize/reinstale os drivers suspeitos acima (vídeo, rede/Wi-Fi, armazenamento, antivírus). Se começou após um driver novo, reverta-o no Gerenciador de Dispositivos.'
            'RAM'      = 'MEMÓRIA RAM. Rode o teste de memória (agendado acima) e, havendo 2 pentes, teste um de cada vez.'
            'DISCO'    = 'DISCO/ARMAZENAMENTO. Faça backup, confira cabo/encaixe, atualize firmware do SSD e driver SATA/NVMe; se SMART/saúde ruim, troque o disco.'
            'HARDWARE' = 'HARDWARE (CPU/placa-mãe/temperatura/fonte). Limpe e confira a refrigeração, atualize a BIOS e teste a RAM.'
            'VIDEO'    = 'DRIVER DE VÍDEO. Instale o driver do site do fabricante (Intel/AMD/NVIDIA ou do notebook).'
            'SISTEMA'  = 'ARQUIVOS DO SISTEMA/DISCO. Os reparos DISM/SFC acima atacam isso; persistindo, reparo in-place com a ISO.'
            'OUTRO'    = 'Código pouco comum: use a coleta (opção 25) e analise o minidump.'
        }
        Write-Host "  $($txtCausa[$top.Key])" -ForegroundColor Yellow
        if ($suspeitoDump) { Write-Host "  O minidump aponta para: $suspeitoDump" -ForegroundColor Yellow }
        Write-Log "Tela azul - causa provável: $($top.Key) $suspeitoDump" 'AVISO'
    }
    if ($chkAgendado -or $memAgendado -or ($rep -and $rep.SfcReparados -gt 0) -or $fastDesligado) {
        Write-Host ''
        Write-Aviso 'REINICIE o computador para concluir (verificação de disco e/ou teste de memória rodam no reinício).'
        Write-Info  'Por acesso remoto a conexão cai durante o reinício; reconecte depois do login.'
    }
    Write-Host ''
    if (Confirm-Acao 'Gerar agora a coleta completa de logs e enviar para a pasta da TI?') { Invoke-ColetaLogs }
}

# ===================== 25. COLETA COMPLETA DE LOGS =====================
# Gera 1 arquivo .txt (para ler ou mandar para uma IA analisar) + 1 .zip (minidumps, .evtx, relatórios HTML)
# e envia os dois para $PastaRedeTI\Coletas\<PC>\.
function Format-Eventos($Eventos, [int]$MaxMsg = 400) {
    $niveis = @{ 1 = 'CRITICO'; 2 = 'ERRO'; 3 = 'AVISO'; 4 = 'INFO'; 0 = 'INFO' }
    foreach ($e in $Eventos) {
        $msg = $null
        try { $msg = $e.Message } catch { }
        if (-not $msg) { $msg = '(sem texto) ' + (($e.Properties | ForEach-Object { [string]$_.Value }) -join ' | ') }
        $msg = ($msg -replace '\s+', ' ').Trim()
        if ($msg.Length -gt $MaxMsg) { $msg = $msg.Substring(0, $MaxMsg) + '...' }
        '{0:yyyy-MM-dd HH:mm:ss} [{1}] {2} (Id {3}): {4}' -f $e.TimeCreated, $niveis[[int]$e.Level], $e.ProviderName, $e.Id, $msg
    }
}

function Invoke-ColetaLogs {
    $carimbo = Get-Date -Format 'yyyyMMdd-HHmm'
    $nomeBase = "Coleta_{0}_{1}" -f $PC, $carimbo
    $pastaTrab = Join-Path $PastaColeta $nomeBase
    $pastaExtras = Join-Path $pastaTrab 'extras'
    New-Item -ItemType Directory -Force -Path $pastaExtras -ErrorAction SilentlyContinue | Out-Null
    $corpo = Join-Path $pastaTrab 'corpo.txt'
    $alertas = New-Object System.Collections.Generic.List[string]
    $swTotal = [Diagnostics.Stopwatch]::StartNew()

    Write-Info "Coletando em $pastaTrab (leva de 3 a 10 minutos)..."
    Write-Host ''
    $secao = {
        param([string]$Nome, [scriptblock]$Bloco)
        Write-Host ("  Coletando: {0,-52}" -f $Nome) -NoNewline
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $txt = ''
        try { $txt = (& $Bloco | Out-String -Width 300) } catch { $txt = "ERRO ao coletar: $($_.Exception.Message)" }
        $cab = @('', ('#' * 100), "## $Nome", ('#' * 100))
        Add-Content -LiteralPath $corpo -Value ($cab + $txt.TrimEnd()) -Encoding UTF8
        Write-Host (" {0,5:N1}s" -f $sw.Elapsed.TotalSeconds) -ForegroundColor DarkGray
    }

    # ---- Sistema ----
    & $secao 'SISTEMA (resumo)' {
        $info = Get-InfoSistema
        foreach ($k in $info.Keys) { '{0,-17}: {1}' -f $k, $info[$k] }
        "Conta que rodou o painel: $ContaElevada"
        $pend = Test-ReinicioPendente
        'Reinício pendente: ' + $(if ($pend) { $pend -join ', ' } else { 'não' })
        $up = (Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
        if ($up.Days -ge 7) { $alertas.Add("PC ligado há $($up.Days) dias sem reiniciar.") }
        if ($pend) { $alertas.Add("Reinício pendente: $($pend -join ', ').") }
        ''
        'Pentes de memória:'
        Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | ForEach-Object { '  {0} {1} GB {2} MHz {3} {4}' -f $_.DeviceLocator, [math]::Round($_.Capacity / 1GB), $_.Speed, $_.Manufacturer, $_.PartNumber }
        'Placa-mãe: ' + ((Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Manufacturer) $($_.Product)" }) -join ', ')
        'Vídeo: ' + ((Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) (driver $($_.DriverVersion) de $(if ($_.DriverDate) { $_.DriverDate.ToString('dd/MM/yyyy') }))" }) -join '; ')
    }
    & $secao 'SYSTEMINFO' { Invoke-Captura 'systeminfo.exe' '' 120 }

    # ---- Discos ----
    & $secao 'DISCOS, SMART E VOLUMES' {
        $dd = Get-SaudeDiscos
        $dd | Format-List | Out-String
        foreach ($d in $dd) { if ($d.Saude -ne 'Healthy') { $alertas.Add("Disco $($d.Nome) com saúde $($d.Saude).") } }
        $sm = Get-SmartFalha
        'SMART com previsão de falha: ' + $(if ($null -eq $sm) { 'SMART indisponível' } elseif ($sm.Count) { $alertas.Add('SMART prevê falha de disco!'); $sm -join ', ' } else { 'nenhum' })
        Get-Volume -ErrorAction SilentlyContinue | Where-Object DriveLetter | Format-Table DriveLetter, FileSystemLabel, FileSystem, DriveType, HealthStatus, @{n='LivreGB';e={[math]::Round($_.SizeRemaining/1GB,1)}}, @{n='TotalGB';e={[math]::Round($_.Size/1GB,1)}} -AutoSize | Out-String
        $livre = Get-EspacoLivreC
        if ($livre -lt 10) { $alertas.Add("Pouco espaço livre no C: ($livre GB).") }
    }

    # ---- Tela azul / hardware ----
    & $secao 'TELAS AZUIS E DESLIGAMENTOS (60 dias)' {
        $h = Get-TelasAzuis 60
        if ($h.Telas.Count) {
            $alertas.Add("$($h.Telas.Count) tela(s) azul(is) em 60 dias; mais frequente: " + (($h.Telas | Group-Object Codigo | Sort-Object Count -Descending | Select-Object -First 1 | ForEach-Object { "$($_.Name) ($($_.Group[0].Nome)) $($_.Count)x" })))
        }
        $h.Telas | ForEach-Object { '{0:yyyy-MM-dd HH:mm} {1} {2} [{3}] {4} | {5}' -f $_.Data, $_.Codigo, $_.Nome, $_.Categoria, $_.Detalhe, $_.Dump }
        "Desligamentos abruptos sem código (Kernel-Power 41 com BugcheckCode 0): $($h.DesligamentosAbruptos)"
        if ($h.DesligamentosAbruptos -gt 2) { $alertas.Add("$($h.DesligamentosAbruptos) desligamentos abruptos em 60 dias (energia/travamento).") }
        ''
        'Desligamentos inesperados (EventLog 6008):'
        Format-Eventos (Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'EventLog'; Id = 6008; StartTime = (Get-Date).AddDays(-60) } -MaxEvents 30 -ErrorAction SilentlyContinue)
        ''
        'Minidumps:'
        Get-ChildItem "$env:SystemRoot\Minidump" -Filter *.dmp -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | ForEach-Object { '  {0}  {1:yyyy-MM-dd HH:mm}  {2} KB' -f $_.Name, $_.LastWriteTime, [math]::Round($_.Length / 1KB) }
        $cc = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -ErrorAction SilentlyContinue
        "CrashDumpEnabled=$($cc.CrashDumpEnabled) AutoReboot=$($cc.AutoReboot) MinidumpDir=$($cc.MinidumpDir)"
        $an = Get-ChildItem $PastaLog -Filter 'AnaliseDump_*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($an) { ''; "Análise de dump já feita neste PC ($($an.Name)):"; Get-Content -LiteralPath $an.FullName -Encoding UTF8 | Select-String -Pattern '^\s*(BUGCHECK_CODE|BUGCHECK_STR|MODULE_NAME|IMAGE_NAME|FAILURE_BUCKET_ID|PROCESS_NAME|SYMBOL_NAME):' | ForEach-Object { '  ' + $_.Line.Trim() } }
    }
    & $secao 'HARDWARE: WHEA, DISCO, MEMÓRIA (30 dias)' {
        $hw = Get-EventosHardware 30
        if ($hw.WHEA.Count) { $alertas.Add("$($hw.WHEA.Count) erro(s) de hardware WHEA em 30 dias.") }
        if ($hw.Disco.Count) { $alertas.Add("$($hw.Disco.Count) erro(s) de disco/controladora em 30 dias.") }
        $ultTeste = $hw.Memoria | Where-Object { $_.Id -in 1101, 1102, 1201, 1202 } | Sort-Object TimeCreated -Descending | Select-Object -First 1
        if ($ultTeste -and $ultTeste.Level -le 2) { $alertas.Add('O último teste de memória do Windows encontrou erros.') }
        '--- WHEA ---';    Format-Eventos ($hw.WHEA | Select-Object -First 50)
        '--- Disco ---';   Format-Eventos ($hw.Disco | Sort-Object TimeCreated -Descending | Select-Object -First 80)
        '--- Teste de memória (180 dias) ---'; Format-Eventos $hw.Memoria
    }
    & $secao 'DRIVERS INSTALADOS NOS ÚLTIMOS 30 DIAS' { Get-DriversRecentes 30 | Format-Table -AutoSize -Wrap | Out-String }
    & $secao 'DISPOSITIVOS COM ERRO' {
        $de = @(Get-DispositivosErro)
        if ($de.Count) { $alertas.Add("$($de.Count) dispositivo(s) com erro de driver."); $de | Format-Table -AutoSize -Wrap | Out-String } else { 'Nenhum.' }
    }
    & $secao 'DRIVERS DE TERCEIROS (não Microsoft)' {
        Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { $_.DriverProviderName -and $_.DriverProviderName -notmatch 'Microsoft' -and $_.DeviceName } |
            Sort-Object DeviceClass, DeviceName | Format-Table DeviceClass, DeviceName, DriverProviderName, DriverVersion, @{n='Data';e={ if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } }}, InfName -AutoSize | Out-String -Width 300
    }

    # ---- Eventos ----
    $desde14 = (Get-Date).AddDays(-14)
    $evSys = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2, 3; StartTime = $desde14 } -MaxEvents 3000 -ErrorAction SilentlyContinue)
    $evApp = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Level = 1, 2, 3; StartTime = $desde14 } -MaxEvents 3000 -ErrorAction SilentlyContinue)
    & $secao 'EVENTOS MAIS FREQUENTES (14 dias, erros e avisos agrupados)' {
        foreach ($par in @(@('System', $evSys), @('Application', $evApp))) {
            "--- $($par[0]) ($($par[1].Count) eventos) ---"
            $par[1] | Group-Object ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 30 | ForEach-Object {
                $ex = $_.Group[0]
                $m = ''
                try { $m = ($ex.Message -replace '\s+', ' ') } catch { }
                if ($m.Length -gt 200) { $m = $m.Substring(0, 200) + '...' }
                '{0,5}x  {1}  (último {2:yyyy-MM-dd HH:mm})  {3}' -f $_.Count, $_.Name, ($_.Group | Sort-Object TimeCreated -Descending | Select-Object -First 1).TimeCreated, $m
            }
            ''
        }
    }
    & $secao 'EVENTOS DO SISTEMA - erros e avisos (14 dias, últimos 500)' { Format-Eventos ($evSys | Select-Object -First 500) }
    & $secao 'EVENTOS DE APLICATIVOS - erros e avisos (14 dias, últimos 500)' { Format-Eventos ($evApp | Select-Object -First 500) }
    & $secao 'TRAVAMENTOS DE PROGRAMAS (30 dias: Application Error/Hang, .NET)' {
        $cr = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error', 'Application Hang', '.NET Runtime', 'Windows Error Reporting'; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 300 -ErrorAction SilentlyContinue | Where-Object { $_.Id -in 1000, 1002, 1026, 1001 })
        'Programas que mais travaram:'
        $cr | Where-Object { $_.Id -in 1000, 1002 } | Group-Object { [string]$_.Properties[0].Value } | Sort-Object Count -Descending | Select-Object -First 15 | ForEach-Object { '  {0,4}x {1}' -f $_.Count, $_.Name }
        ''
        Format-Eventos ($cr | Select-Object -First 150) 600
    }
    & $secao 'MONITOR DE CONFIABILIDADE (30 dias)' {
        $lim = [Management.ManagementDateTimeConverter]::ToDmtfDateTime((Get-Date).AddDays(-30))
        Get-CimInstance Win32_ReliabilityRecords -Filter "TimeGenerated > '$lim'" -ErrorAction Stop -OperationTimeoutSec 90 |
            Sort-Object TimeGenerated -Descending | Select-Object -First 150 | ForEach-Object {
                $m = ($_.Message -replace '\s+', ' '); if ($m.Length -gt 300) { $m = $m.Substring(0, 300) + '...' }
                '{0:yyyy-MM-dd HH:mm} {1} | {2} | {3}' -f $_.TimeGenerated, $_.SourceName, $_.ProductName, $m
            }
    }

    # ---- Atualizações e software ----
    & $secao 'ATUALIZAÇÕES INSTALADAS (KB)' { Get-HotFix -ErrorAction SilentlyContinue | Sort-Object InstalledOn -Descending | Select-Object -First 40 | Format-Table HotFixID, Description, InstalledOn -AutoSize | Out-String }
    & $secao 'HISTÓRICO DO WINDOWS UPDATE (últimos 60)' {
        $s = Get-WUSession; $b = $s.CreateUpdateSearcher(); $n = $b.GetTotalHistoryCount()
        $res = @{ 1 = 'Em andamento'; 2 = 'OK'; 3 = 'OK c/ erros'; 4 = 'FALHOU'; 5 = 'Abortado' }
        $falhas = 0
        if ($n -gt 0) {
            foreach ($u in $b.QueryHistory(0, [math]::Min($n, 60))) {
                if ($u.ResultCode -eq 4) { $falhas++ }
                '{0:yyyy-MM-dd HH:mm} [{1}] 0x{2:X8} {3}' -f $u.Date, $res[[int]$u.ResultCode], $u.HResult, $u.Title
            }
        }
        if ($falhas -ge 3) { $alertas.Add("$falhas atualizações com FALHA no histórico do Windows Update.") }
    }
    & $secao 'PROGRAMAS INSTALADOS' {
        $chaves = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', "$($UsuarioLogado.Registro)\Software\Microsoft\Windows\CurrentVersion\Uninstall\*")
        Get-ItemProperty $chaves -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and -not $_.SystemComponent } |
            Sort-Object DisplayName -Unique | Format-Table DisplayName, DisplayVersion, Publisher, InstallDate -AutoSize | Out-String -Width 300
    }
    & $secao 'OFFICE' {
        $c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
        if ($c2r) { "Produtos: $($c2r.ProductReleaseIds)  Versão: $($c2r.VersionToReport)  Plataforma: $($c2r.Platform)  Canal: $($c2r.CDNBaseUrl)" } else { 'Office Click-to-Run não encontrado.' }
    }
    & $secao 'INICIALIZAÇÃO AUTOMÁTICA' {
        Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue | Format-Table Name, Command, Location, User -AutoSize -Wrap | Out-String -Width 300
    }
    & $secao 'SERVIÇOS AUTOMÁTICOS PARADOS' {
        Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch '^(gupdate|edgeupdate|sppsvc|RemoteRegistry|MapsBroker|wuauserv|TrustedInstaller|clr_optimization|WbioSrvc|tiledatamodelsvc|ShellHWDetection|BITS)' } |
            Format-Table Name, DisplayName, State, ExitCode -AutoSize | Out-String
    }
    & $secao 'PROCESSOS (top 25 por memória) E USO ATUAL' {
        $os = Get-CimInstance Win32_OperatingSystem
        'CPU agora: {0}%   RAM em uso: {1}%' -f (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average, [math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100)
        Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 25 | Format-Table ProcessName, Id, @{n='RAM_MB';e={[math]::Round($_.WorkingSet64/1MB)}}, @{n='CPU_s';e={[math]::Round($_.CPU)}}, Path -AutoSize | Out-String -Width 300
    }

    # ---- Rede e domínio ----
    & $secao 'REDE: IPCONFIG /ALL' { Invoke-Captura 'ipconfig.exe' '/all' 60 }
    & $secao 'REDE: ADAPTADORES, PERFIL, ROTAS, PROXY, FIREWALL' {
        Get-NetAdapter -ErrorAction SilentlyContinue | Format-Table Name, InterfaceDescription, Status, LinkSpeed, MacAddress, DriverVersion -AutoSize | Out-String -Width 300
        Get-NetConnectionProfile -ErrorAction SilentlyContinue | Format-Table InterfaceAlias, Name, NetworkCategory, IPv4Connectivity -AutoSize | Out-String
        Get-NetFirewallProfile -ErrorAction SilentlyContinue | Format-Table Name, Enabled, DefaultInboundAction -AutoSize | Out-String
        Invoke-Captura 'netsh.exe' 'winhttp show proxy' 30
        Invoke-Captura 'route.exe' 'print -4' 30
    }
    & $secao 'REDE: TESTES (gateway, domínio, internet)' {
        $gw = (Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1).IPv4DefaultGateway.NextHop
        foreach ($alvo in (@($gw, $Dominio, '8.8.8.8', 'www.microsoft.com') | Where-Object { $_ })) {
            $p = Test-Connection -ComputerName $alvo -Count 4 -ErrorAction SilentlyContinue
            if ($p) { 'Ping {0}: {1} ms, perda {2}%' -f $alvo, [math]::Round(($p | Measure-Object ResponseTime -Average).Average), ((4 - @($p).Count) * 25) }
            else { "Ping ${alvo}: SEM RESPOSTA"; if ($alvo -eq $gw) { $alertas.Add('Gateway não responde ao ping.') } }
        }
        if (-not $Dominio) { 'PC fora de domínio: testes de domínio pulados.'; return }
        try { 'DNS do domínio: ' + ((Resolve-DnsName $Dominio -Type A -DnsOnly -ErrorAction Stop | Where-Object Type -eq 'A').IPAddress -join ', ') } catch { "DNS do domínio: FALHOU ($($_.Exception.Message))"; $alertas.Add("Não resolve o DNS do domínio $Dominio.") }
        foreach ($porta in 53, 88, 389, 445) {
            $t = Test-NetConnection -ComputerName $Dominio -Port $porta -WarningAction SilentlyContinue
            'Porta {0} no domínio: {1}' -f $porta, $(if ($t.TcpTestSucceeded) { 'aberta' } else { 'FECHADA' })
        }
    }
    & $secao 'DOMÍNIO: DC, CANAL SEGURO, HORÁRIO, KERBEROS' {
        if (-not $Dominio) { 'PC fora de domínio.'; Invoke-Captura 'w32tm.exe' '/query /status' 30; return }
        $st = Get-StatusDominio
        $st | Format-List | Out-String
        if ($st.MembroDominio -and $st.CanalSeguro -eq $false) { $alertas.Add('Relação de confiança com o domínio QUEBRADA (canal seguro).') }
        if ($null -ne $st.DiferencaHorarioSeg -and [math]::Abs($st.DiferencaHorarioSeg) -gt 120) { $alertas.Add("Horário diferente do servidor em $([math]::Round($st.DiferencaHorarioSeg)) s.") }
        Invoke-Captura 'nltest.exe' "/dsgetdc:$Dominio" 30
        Invoke-Captura 'w32tm.exe' '/query /status' 30
        Invoke-Captura 'klist.exe' '-li 0x3e7' 30
    }
    & $secao 'GPO (gpresult do computador e do usuário logado)' {
        Invoke-Captura 'gpresult.exe' '/r /scope computer' 120
        if (-not $UsuarioLogado.Fallback) { Invoke-Captura 'gpresult.exe' "/r /scope user /user `"$($UsuarioLogado.Nome)`"" 120 }
        'Erros de GPO (7 dias):'
        Format-Eventos (Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-GroupPolicy'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 40 -ErrorAction SilentlyContinue)
    }

    # ---- Segurança, energia, impressão ----
    & $secao 'SEGURANÇA: ANTIVÍRUS, DEFENDER, BITLOCKER' {
        'Antivírus: ' + ((Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue).displayName -join ', ')
        try { Get-MpComputerStatus -ErrorAction Stop | Select-Object AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated, QuickScanEndTime | Format-List | Out-String } catch { 'Defender: indisponível' }
        Invoke-Captura 'manage-bde.exe' '-status' 60
    }
    & $secao 'ENERGIA E BATERIA' {
        Invoke-Captura 'powercfg.exe' '/a' 30
        Invoke-Captura 'powercfg.exe' '/lastwake' 30
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
        if ($bat) {
            $bat | Format-List Name, EstimatedChargeRemaining, BatteryStatus | Out-String
            [void](Invoke-Captura 'powercfg.exe' "/batteryreport /output `"$pastaExtras\bateria.html`"" 60)
            'Relatório de bateria: extras\bateria.html'
        } else { 'Sem bateria (desktop).' }
        'Inicialização rápida (HiberbootEnabled): ' + (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -ErrorAction SilentlyContinue).HiberbootEnabled
    }
    & $secao 'IMPRESSORAS' {
        Get-Printer -ErrorAction SilentlyContinue | Format-Table Name, PrinterStatus, PortName, DriverName, Shared -AutoSize | Out-String -Width 300
        'Serviço Spooler: ' + (Get-Service Spooler -ErrorAction SilentlyContinue).Status
        Format-Eventos (Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-PrintService/Admin'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 30 -ErrorAction SilentlyContinue)
    }
    & $secao 'PERFIS DE USUÁRIO' {
        Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special } | ForEach-Object {
            $nm = $_.SID; try { $nm = (New-Object System.Security.Principal.SecurityIdentifier($_.SID)).Translate([System.Security.Principal.NTAccount]).Value } catch { }
            '{0,-35} {1,-40} último uso: {2}  {3}' -f $nm, $_.LocalPath, $(if ($_.LastUseTime) { $_.LastUseTime.ToString('yyyy-MM-dd') }), $(if ($_.Status -band 8) { '[PERFIL TEMPORÁRIO/CORROMPIDO?]' })
        }
    }
    & $secao 'LOGS DE REPARO (CBS/SFC e DISM - final)' {
        '--- CBS.log: linhas [SR] (SFC) ---'
        Select-String -LiteralPath "$env:SystemRoot\Logs\CBS\CBS.log" -Pattern '\[SR\] (Cannot repair|Repaired|Repairing|Verify complete)' -ErrorAction SilentlyContinue | Select-Object -Last 60 | ForEach-Object { $_.Line }
        '--- DISM.log: últimas 80 linhas ---'
        Get-Content "$env:SystemRoot\Logs\DISM\dism.log" -Tail 80 -ErrorAction SilentlyContinue
    }
    & $secao 'HISTÓRICO DO PAINEL NESTE PC (últimas 150 ações)' { Get-Content -LiteralPath $LogHistorico -Tail 150 -Encoding UTF8 -ErrorAction SilentlyContinue }

    # ---- Extras binários para o .zip ----
    Write-Host ("  Coletando: {0,-52}" -f 'EXTRAS (minidumps, .evtx, gpresult HTML)') -NoNewline
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Get-ChildItem "$env:SystemRoot\Minidump" -Filter *.dmp -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 5 |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $pastaExtras -ErrorAction SilentlyContinue }
    foreach ($lg in @('System', 'Application', 'Setup')) { [void](Invoke-Captura 'wevtutil.exe' "epl $lg `"$pastaExtras\$lg.evtx`"" 120) }
    [void](Invoke-Captura 'gpresult.exe' "/h `"$pastaExtras\gpresult.html`" /f" 180)
    Get-ChildItem $PastaLog -Filter 'AnaliseDump_*.txt' -ErrorAction SilentlyContinue | Copy-Item -Destination $pastaExtras -ErrorAction SilentlyContinue
    Write-Host (" {0,5:N1}s" -f $sw.Elapsed.TotalSeconds) -ForegroundColor DarkGray

    # ---- Monta o .txt final: cabeçalho + alertas + corpo ----
    $arqTxt = Join-Path $PastaColeta "$nomeBase.txt"
    $topo = @(
        "COLETA DE DIAGNÓSTICO - $PC - $(Get-Date -Format 'dd/MM/yyyy HH:mm')"
        "Gerada pelo Painel de Suporte da TI $(if ($Empresa) { "$Empresa " })v$VersaoKit, conta: $ContaElevada, usuário logado: $($UsuarioLogado.Nome)"
        "Tempo de coleta: $([math]::Round($swTotal.Elapsed.TotalSeconds)) s"
        ''
        'INSTRUÇÕES PARA QUEM FOR ANALISAR (pessoa ou IA):'
        "  Este arquivo reúne o estado de um PC Windows $(if ($Dominio) { "do domínio $Dominio ($ServidorDC)" } else { 'fora de domínio' })."
        '  Comece pelos ALERTAS AUTOMÁTICOS, depois TELAS AZUIS, HARDWARE e EVENTOS MAIS FREQUENTES.'
        '  Aponte a causa mais provável, as evidências (seção + linha) e os passos de correção em ordem.'
        '  O .zip de mesmo nome tem minidumps (.dmp), logs .evtx completos e o gpresult em HTML.'
        ''
        ('#' * 100)
        '## ALERTAS AUTOMÁTICOS'
        ('#' * 100)
    )
    if ($alertas.Count) { $topo += ($alertas | ForEach-Object { "  - $_" }) } else { $topo += '  Nenhum alerta automático.' }
    Set-Content -LiteralPath $arqTxt -Value $topo -Encoding UTF8
    Get-Content -LiteralPath $corpo -Encoding UTF8 | Add-Content -LiteralPath $arqTxt -Encoding UTF8
    Remove-Item -LiteralPath $corpo -Force -ErrorAction SilentlyContinue
    Copy-Item -LiteralPath $arqTxt -Destination $pastaTrab -ErrorAction SilentlyContinue

    $arqZip = Join-Path $PastaColeta "$nomeBase.zip"
    try {
        Compress-Archive -Path (Join-Path $pastaTrab '*') -DestinationPath $arqZip -CompressionLevel Optimal -Force -ErrorAction Stop
        Remove-Item -LiteralPath $pastaTrab -Recurse -Force -ErrorAction SilentlyContinue
    } catch { Write-Aviso "Não consegui compactar: $($_.Exception.Message)"; $arqZip = $null }

    Write-Host ''
    Write-Ok ("Coleta pronta em {0:N0} s:" -f $swTotal.Elapsed.TotalSeconds)
    Write-Info "  $arqTxt  ($([math]::Round((Get-Item $arqTxt).Length / 1KB)) KB)"
    if ($arqZip) { Write-Info "  $arqZip  ($([math]::Round((Get-Item $arqZip).Length / 1MB, 1)) MB)" }
    Write-Log "Coleta gerada: $arqTxt" 'OK'
    if ($alertas.Count) {
        Write-Host ''
        Write-Host '  Alertas encontrados:' -ForegroundColor Yellow
        $alertas | ForEach-Object { Write-Host "   - $_" -ForegroundColor Yellow }
    }

    Write-Parte 'Envio para a pasta da TI'
    $envio = @($arqTxt); if ($arqZip) { $envio += $arqZip }
    $dest = Send-ParaRedeTI -Arquivos $envio -SubPasta $PC
    Add-Resultado 'Coleta gerada' (Test-Path -LiteralPath $arqTxt) $arqTxt 'Confira o espaço livre no C: e rode de novo.'
    if ($dest -or @($PastaRedeTI).Count) {
        Add-Resultado 'Coleta enviada para a pasta de rede da TI' ([bool]$dest) "$dest" "Confira se $(@($PastaRedeTI)[0]) está acessível, ou pegue o arquivo pela transferência do acesso remoto em $PastaColeta."
    }
    if (-not $dest -and (Confirm-Acao 'Abrir a pasta da coleta nesta máquina?')) { Start-Process explorer.exe "/select,`"$arqTxt`"" }
}
function Opcao-ColetaLogs { Invoke-ColetaLogs }

# ===================== 26. DOMÍNIO =====================
function Get-StatusDominio {
    $cs = Get-CimInstance Win32_ComputerSystem
    $membro = [bool]($cs.PartOfDomain -and $Dominio -and ($cs.Domain -ieq $Dominio))
    $dc = $null; $dcOk = $false; $scOk = $false; $dif = $null; $kOk = $false
    if ($membro) {
        $dcOut = (nltest /dsgetdc:$Dominio 2>&1 | Out-String); $dcOk = ($LASTEXITCODE -eq 0)
        if ($dcOut -match 'DC:\s*\\\\(\S+)') { $dc = $Matches[1] }
        $scOut = (nltest /sc_verify:$Dominio 2>&1 | Out-String)
        $scOk  = ($LASTEXITCODE -eq 0) -and ([regex]::Matches($scOut, 'NERR_Success').Count -ge 2)
        if ($scOut -match 'ACCESS_DENIED') { $scOk = $null }   # sem admin não dá para testar: "desconhecido", não "quebrado"
        if ($dc) {
            $w32 = (w32tm /stripchart /computer:$dc /samples:1 /dataonly 2>&1 | Out-String)
            $m = [regex]::Matches($w32, '([+-]?\d+[.,]\d+)s')
            if ($m.Count) { $dif = [double]::Parse($m[$m.Count - 1].Groups[1].Value.Replace(',', '.'), [Globalization.CultureInfo]::InvariantCulture) }
        }
        $kOk = (klist -li 0x3e7 2>&1 | Out-String) -match [regex]::Escape("krbtgt/$($Dominio.ToUpper())")
    }
    $redeDom = [bool](Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object NetworkCategory -eq 'DomainAuthenticated')
    $ipsDC  = @(if ($Dominio) { Resolve-DnsName $Dominio -Type A -DnsOnly -ErrorAction SilentlyContinue | Where-Object Type -eq 'A' | Select-Object -ExpandProperty IPAddress })
    $dnsCfg = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } |
                ForEach-Object { $_.DNSServer | Where-Object AddressFamily -eq 2 | Select-Object -ExpandProperty ServerAddresses })
    [pscustomobject]@{
        MembroDominio       = $membro
        DominioAtual        = $cs.Domain
        DC                  = $dc
        DCEncontrado        = $dcOk
        CanalSeguro         = $scOk
        DiferencaHorarioSeg = $dif
        KerberosMaquina     = $kOk
        RedeComoDominio     = $redeDom
        DnsConfigurado      = ($dnsCfg -join ', ')
        DnsApontaParaDC     = [bool]($dnsCfg | Where-Object { $ipsDC -contains $_ } | Select-Object -First 1)
        IPsDoDominio        = ($ipsDC -join ', ')
    }
}
function Opcao-Dominio {
    if (-not $Dominio) { Write-Aviso 'Este PC não está em domínio e nenhum foi configurado no topo do script: nada a verificar aqui.'; return }
    Write-Parte 'PARTE 1 - Diagnóstico'
    $st = Get-StatusDominio
    if (-not $st.MembroDominio) {
        Add-Resultado "PC no domínio $Dominio" $false "(está em: $($st.DominioAtual))" 'Este PC não está no domínio: ingresse-o em Sistema > Sobre > Domínio ou Grupo de Trabalho.'
        return
    }
    Write-Info ("DC: {0}   DNS da placa: {1}   IPs do domínio: {2}" -f $st.DC, $st.DnsConfigurado, $st.IPsDoDominio)
    if (-not $st.DnsApontaParaDC) { Write-Aviso "O DNS da placa de rede NÃO aponta para o domínio (deve ser: $ServidorDC). Corrija no DHCP/placa." }

    Write-Parte 'PARTE 2 - Correções'
    if ($null -eq $st.CanalSeguro) {
        # Acesso negado no teste não é o mesmo que confiança quebrada
        Write-Aviso 'Não deu para testar a relação de confiança com esta conta (acesso negado). Abra o painel com uma conta de admin do domínio.'
    } elseif (-not $st.CanalSeguro) {
        Write-Aviso 'Relação de confiança com o domínio QUEBRADA.'
        if (Confirm-Acao 'Reparar agora (precisa de usuário/senha de admin do domínio)?') {
            $reparado = $false
            for ($t = 1; $t -le 3 -and -not $reparado; $t++) {
                $cred = Get-CredencialAdmin
                if (-not $cred) { Write-Aviso 'Cancelado.'; break }
                try { $reparado = [bool](Test-ComputerSecureChannel -Repair -Credential $cred -ErrorAction Stop) }
                catch { Write-Erro "Erro: $($_.Exception.Message)" }
            }
            if ($reparado) { Write-Ok 'Relação de confiança reparada.'; Write-Log 'Canal seguro reparado' 'OK' }
        }
    } else { Write-Ok 'Relação de confiança OK.' }
    if ($null -ne $st.DiferencaHorarioSeg -and [math]::Abs($st.DiferencaHorarioSeg) -gt 60) {
        Write-Aviso ("Horário difere do servidor em {0:N0} s. Sincronizando..." -f $st.DiferencaHorarioSeg)
        & w32tm /config /syncfromflags:domhier /update 2>&1 | Out-Null
        Restart-Service w32time -Force -ErrorAction SilentlyContinue
        & w32tm /resync /force 2>&1 | Out-Null
    } else { Write-Ok 'Horário OK.' }
    if (-not $st.RedeComoDominio) {
        Write-Aviso 'Rede não reconhecida como de domínio (firewall no perfil Público). Reavaliando (até 60 s)...'
        Restart-Service NlaSvc -Force -ErrorAction SilentlyContinue
        for ($i = 0; $i -lt 12 -and -not (Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object NetworkCategory -eq 'DomainAuthenticated'); $i++) { Start-Sleep -Seconds 5 }
    } else { Write-Ok 'Rede reconhecida como domínio.' }
    Write-Host '  Atualizando GPO do computador (até 2 min)...' -ForegroundColor Gray
    'N' | gpupdate /target:computer /force /wait:120 2>&1 | Out-Null
    $gpOk = ($LASTEXITCODE -eq 0)
    & ipconfig /registerdns 2>&1 | Out-Null

    Write-Parte 'PARTE 3 - Verificações'
    $st2 = Get-StatusDominio
    Add-Resultado 'Controlador de domínio encontrado' $st2.DCEncontrado $st2.DC "Confira o DNS da placa (deve ser: $ServidorDC) e o link com o servidor (opção 9)."
    if ($null -eq $st2.CanalSeguro) { Write-Aviso 'Relação de confiança (canal seguro): não testada, acesso negado com esta conta.' }
    else { Add-Resultado 'Relação de confiança (canal seguro)' ([bool]$st2.CanalSeguro) '' 'Rode de novo e repare com admin do domínio; persistindo, tire e coloque o PC no domínio.' }
    Add-Resultado 'Horário igual ao servidor (±2 min)' ($null -ne $st2.DiferencaHorarioSeg -and [math]::Abs($st2.DiferencaHorarioSeg) -le 120) $(if ($null -ne $st2.DiferencaHorarioSeg) { '{0:N1} s' -f $st2.DiferencaHorarioSeg }) 'Confira data/fuso/bateria da BIOS e rode de novo.'
    Add-Resultado 'DNS aponta para o servidor do domínio' $st2.DnsApontaParaDC $st2.DnsConfigurado "Ajuste o DNS (no DHCP ou na placa de rede) para: $ServidorDC."
    Add-Resultado 'Rede reconhecida como domínio' $st2.RedeComoDominio '' 'Reinicie o PC; se continuar Pública, confira o DNS e o acesso ao servidor do domínio.'
    Add-Resultado 'GPO do computador aplicada' $gpOk '' 'Rode "gpupdate /force" de novo após reiniciar; detalhes na coleta (opção 25).'
    Add-Resultado 'Kerberos da máquina' $st2.KerberosMaquina '' 'Reinicie o PC; com a confiança e o horário OK o ticket volta.'
}

# ===================== MENU =====================
$Acoes = [ordered]@{
    '1'  = @('Limpeza de arquivos temporários',            ${function:Opcao-LimpezaTemp})
    '2'  = @('Limpeza de disco avançada',                  ${function:Opcao-LimpezaAvancada})
    '3'  = @('Reparo completo do Windows (DISM + SFC)',    ${function:Opcao-ReparoWindows})
    '4'  = @('Resetar e reparar Windows Update',           ${function:Opcao-ResetWU})
    '5'  = @('Verificar o disco C:',                       ${function:Opcao-ChkDsk})
    '6'  = @('Saúde do disco (HD/SSD)',                    ${function:Opcao-SaudeDisco})
    '7'  = @('Reset de rede (IP, Winsock e DNS)',          ${function:Opcao-ResetRede})
    '8'  = @('Informações de rede',                        ${function:Opcao-InfoRede})
    '9'  = @('Testes de conectividade',                    ${function:Opcao-Conectividade})
    '10' = @('Limpar cache de DNS',                        ${function:Opcao-FlushDNS})
    '11' = @('Abrir Conexões de Rede',                     ${function:Opcao-ConexoesRede})
    '12' = @('Limpar fila de impressão travada',           ${function:Opcao-FilaImpressao})
    '13' = @('Listar impressoras',                         ${function:Opcao-Impressoras})
    '14' = @('Informações do sistema (ficha do PC)',       ${function:Opcao-InfoSistema})
    '15' = @('Monitor de recursos e processos',            ${function:Opcao-Monitor})
    '16' = @('Dispositivos com erro',                      ${function:Opcao-DispositivosErro})
    '17' = @('Atualizar drivers (Windows Update)',         ${function:Opcao-Drivers})
    '18' = @('Procurar atualizações do Windows',           ${function:Opcao-AtualizacoesWindows})
    '19' = @('Baixar ou instalar Driver Booster',          ${function:Opcao-DriverBooster})
    '20' = @('Portal de login e licenças (Microsoft 365)', ${function:Opcao-Portal365})
    '21' = @('Executar ou baixar Office Tool Plus',        ${function:Opcao-OfficeToolPlus})
    '22' = @('Verificar status da licença do Office',      ${function:Opcao-LicencaOffice})
    '23' = @('Ver registro de ações e erros deste PC',     ${function:Opcao-VerLog})
    '24' = @('TELA AZUL: diagnosticar e reparar tudo',     ${function:Opcao-TelaAzul})
    '25' = @('COLETAR LOGS COMPLETOS e enviar para a TI',  ${function:Opcao-ColetaLogs})
    '26' = @('Domínio: diagnosticar e reparar',            ${function:Opcao-Dominio})
}
$Secoes = @(
    @{ T = 'PROBLEMAS GRAVES';         I = '24', '25' }
    @{ T = 'MANUTENÇÃO DO SISTEMA';    I = '1', '2', '3', '4', '5', '6' }
    @{ T = 'REDE, INTERNET E DOMÍNIO'; I = '7', '8', '9', '10', '11', '26' }
    @{ T = 'IMPRESSÃO';                I = '12', '13' }
    @{ T = 'DIAGNÓSTICO';              I = '14', '15', '23' }
    @{ T = 'DRIVERS E ATUALIZAÇÕES';   I = '16', '17', '18', '19' }
    @{ T = 'OFFICE E LICENÇAS';        I = '20', '21', '22' }
)

function Show-Menu {
    Clear-Host
    $Host.UI.RawUI.WindowTitle = "$Titulo - $PC"
    $l = '=' * 64
    Write-Host $l -ForegroundColor DarkCyan
    Write-Host "              PAINEL DE SUPORTE DA TI$(if ($Empresa) { " - $($Empresa.ToUpper())" })   v$VersaoKit" -ForegroundColor Cyan
    Write-Host $l -ForegroundColor DarkCyan
    Write-Host '  PC: ' -NoNewline; Write-Host $PC -ForegroundColor White -NoNewline
    Write-Host '   Usuário logado: ' -NoNewline; Write-Host $UsuarioLogado.Nome -ForegroundColor White
    if ($UsuarioLogado.Fallback) { Write-Host '  (ninguém logado na tela)' -ForegroundColor Yellow }
    elseif ($ContaElevada -ne $UsuarioLogado.Nome) { Write-Host "  Elevado como: $ContaElevada" -ForegroundColor DarkGray }
    Write-Host ("  C: livre: {0} GB   Logs: {1}" -f (Get-EspacoLivreC), $PastaLog) -ForegroundColor DarkGray
    # Duas colunas para caber na tela do acesso remoto
    $linhas = New-Object System.Collections.Generic.List[object]
    foreach ($s in $Secoes) {
        $linhas.Add(@{ Tipo = 'T'; Texto = $s.T })
        foreach ($n in $s.I) { $linhas.Add(@{ Tipo = 'I'; Num = $n; Texto = $Acoes[$n][0] }) }
    }
    $meio = [math]::Ceiling($linhas.Count / 2)
    # Não deixa um título sozinho no fim da coluna 1
    if ($linhas[$meio - 1].Tipo -eq 'T') { $meio-- }
    $col1 = $linhas.GetRange(0, $meio); $col2 = $linhas.GetRange($meio, $linhas.Count - $meio)
    Write-Host ''
    for ($i = 0; $i -lt [math]::Max($col1.Count, $col2.Count); $i++) {
        foreach ($col in @($col1, $col2)) {
            if ($i -ge $col.Count) { Write-Host (' ' * 54) -NoNewline; continue }
            $it = $col[$i]
            if ($it.Tipo -eq 'T') {
                Write-Host ('  {0,-52}' -f "--- $($it.Texto) ---") -ForegroundColor Cyan -NoNewline
            } else {
                $corTxt = if ($it.Num -in '24', '25') { 'White' } else { 'Gray' }
                Write-Host '  [' -NoNewline; Write-Host ('{0,2}' -f $it.Num) -ForegroundColor Yellow -NoNewline
                Write-Host ('] {0,-47}' -f $it.Texto) -ForegroundColor $corTxt -NoNewline
            }
        }
        Write-Host ''
    }
    Write-Host ''
    Write-Host '  [' -NoNewline; Write-Host ' 0' -ForegroundColor Yellow -NoNewline; Write-Host '] Sair'
    Write-Host ''
}

try {
    $buf = $Host.UI.RawUI.BufferSize
    if ($buf.Width -lt 112) { $buf.Width = 112; $Host.UI.RawUI.BufferSize = $buf }
    $win = $Host.UI.RawUI.WindowSize
    $max = $Host.UI.RawUI.MaxPhysicalWindowSize
    $win.Width = [math]::Min(112, $max.Width); $win.Height = [math]::Min(42, $max.Height)
    $Host.UI.RawUI.WindowSize = $win
} catch { }

Write-Log "===== Painel aberto (v$VersaoKit) | usuário logado: $($UsuarioLogado.Nome) | arquivo: $ArquivoKit ====="
$sair = $false
while (-not $sair) {
    Show-Menu
    $bruto = (Read-Host '  Escolha uma opção').Trim()
    if ($bruto -match '^0+$') { $sair = $true; continue }
    $op = $bruto.TrimStart('0')
    if (-not $op) { continue }
    if ($Acoes.Contains($op)) {
        Invoke-Acao -Nome ("[{0}] {1}" -f $op, $Acoes[$op][0]) -Bloco $Acoes[$op][1]
    } else {
        Write-Host '  Opção inválida.' -ForegroundColor Red
        Start-Sleep -Milliseconds 800
    }
}
Write-Log '===== Painel encerrado ====='
if ($ArquivoLog) { try { Stop-Transcript | Out-Null } catch { } }
