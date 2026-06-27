<#
.SYNOPSIS
    Varredura e limpeza segura do PC: limpa caches/temporarios, mapeia os
    maiores arquivos e permite excluir arquivos com confirmacao.

.DESCRIPTION
    - Limpa apenas locais conhecidos e seguros (TEMP, cache de navegadores, etc).
    - Nunca toca em pastas criticas do sistema (Windows, Arquivos de Programas, etc).
    - Lista os maiores arquivos de uma pasta a sua escolha.
    - Pede confirmacao antes de excluir qualquer coisa.

.PARAMETER WhatIf
    Modo simulacao: mostra o que SERIA feito, sem apagar nada.

.EXAMPLE
    .\Limpeza-PC.ps1
    .\Limpeza-PC.ps1 -WhatIf      # so simula, nao apaga nada

.NOTES
    Recomendado rodar como Administrador para limpar caches do sistema.
    Politica de execucao: se bloquear, rode antes:
      Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [int]$TopN = 25,                 # quantos "maiores arquivos" listar
    [long]$MinTamanhoMB = 100        # tamanho minimo (MB) para entrar na lista de grandes
)

# ----------------------------------------------------------------------------
#  Listas de seguranca
# ----------------------------------------------------------------------------

# Pastas PROTEGIDAS: nada aqui dentro pode ser apagado/limpo automaticamente.
$PastasProtegidas = @(
    $env:WinDir,                                   # C:\Windows
    "$env:SystemDrive\Program Files",
    "$env:SystemDrive\Program Files (x86)",
    "$env:SystemDrive\ProgramData\Microsoft\Windows",
    "$env:SystemDrive\Boot",
    "$env:SystemDrive\Recovery",
    "$env:SystemDrive\System Volume Information",
    "$env:SystemDrive\`$Recycle.Bin",
    "$env:USERPROFILE\Documents",                  # protege documentos do usuario
    "$env:USERPROFILE\Desktop",
    "$env:USERPROFILE\Pictures",
    "$env:USERPROFILE\Videos"
) | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\').ToLower() }

# Extensoes que NUNCA devem ser sugeridas para exclusao em massa.
$ExtensoesCriticas = @('.sys', '.dll', '.exe', '.drv', '.efi', '.msi', '.cat', '.inf')

function Test-CaminhoProtegido {
    param([string]$Caminho)
    $c = $Caminho.TrimEnd('\').ToLower()
    foreach ($p in $PastasProtegidas) {
        if ($c -eq $p -or $c.StartsWith($p + '\')) { return $true }
    }
    return $false
}

function Format-Tamanho {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ("{0:N2} GB" -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ("{0:N2} MB" -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ("{0:N2} KB" -f ($Bytes / 1KB)) }
    return "$Bytes B"
}

# Acumuladores globais para o resumo final
$script:TotalLiberado = 0           # bytes liberados no total (limpeza + exclusoes)
$script:ItensExcluidos = New-Object System.Collections.Generic.List[object]

function Add-Resumo {
    param([string]$Descricao, [long]$Bytes)
    $script:TotalLiberado += $Bytes
    $script:ItensExcluidos.Add([pscustomobject]@{ Item = $Descricao; Bytes = $Bytes })
}

function Write-Titulo {
    param([string]$Texto)
    Write-Host ""
    Write-Host ("=" * 70) -ForegroundColor Cyan
    Write-Host "  $Texto" -ForegroundColor Cyan
    Write-Host ("=" * 70) -ForegroundColor Cyan
}

# ----------------------------------------------------------------------------
#  1) Limpeza de caches e temporarios (locais seguros)
# ----------------------------------------------------------------------------

function Invoke-LimpezaTemporarios {
    Write-Titulo "Limpeza de caches e arquivos temporarios"

    $alvos = [ordered]@{
        "Temp do usuario"          = $env:TEMP
        "Temp do Windows"          = "$env:WinDir\Temp"
        "Prefetch"                 = "$env:WinDir\Prefetch"
        "Cache Windows Update"     = "$env:WinDir\SoftwareDistribution\Download"
        "Miniaturas (thumbnails)"  = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
        "Cache Chrome"             = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache"
        "Cache Edge"               = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"
        "Cache Firefox"            = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"
        "Crash Dumps"              = "$env:LOCALAPPDATA\CrashDumps"
        "Cache de pacotes NuGet"   = "$env:USERPROFILE\.nuget\packages"
        "Cache npm"                = "$env:APPDATA\npm-cache"
        "Cache pip"                = "$env:LOCALAPPDATA\pip\Cache"
    }

    $totalLiberado = 0

    foreach ($nome in $alvos.Keys) {
        $caminho = $alvos[$nome]
        if (-not $caminho -or -not (Test-Path $caminho)) {
            Write-Host ("  [--] {0,-26} (nao encontrado)" -f $nome) -ForegroundColor DarkGray
            continue
        }
        if (Test-CaminhoProtegido $caminho) {
            Write-Host ("  [!!] {0,-26} PROTEGIDO - ignorado" -f $nome) -ForegroundColor Yellow
            continue
        }

        try {
            $itens = Get-ChildItem -LiteralPath $caminho -Recurse -Force -ErrorAction SilentlyContinue
            $tamanho = ($itens | Where-Object { -not $_.PSIsContainer } |
                Measure-Object -Property Length -Sum).Sum
            if (-not $tamanho) { $tamanho = 0 }

            if ($PSCmdlet.ShouldProcess($caminho, "Limpar ($(Format-Tamanho $tamanho))")) {
                $itens | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host ("  [OK] {0,-26} liberado ~{1}" -f $nome, (Format-Tamanho $tamanho)) -ForegroundColor Green
                $totalLiberado += $tamanho
                Add-Resumo "Cache/Temp: $nome" $tamanho
            }
            else {
                Write-Host ("  [SIM] {0,-25} liberaria ~{1}" -f $nome, (Format-Tamanho $tamanho)) -ForegroundColor DarkCyan
            }
        }
        catch {
            Write-Host ("  [ERRO] {0}: {1}" -f $nome, $_.Exception.Message) -ForegroundColor Red
        }
    }

    Write-Host ""
    Write-Host ("  Total liberado nesta etapa: {0}" -f (Format-Tamanho $totalLiberado)) -ForegroundColor Green

    # Lixeira
    if ($PSCmdlet.ShouldProcess("Lixeira", "Esvaziar")) {
        try {
            Clear-RecycleBin -Force -ErrorAction Stop
            Write-Host "  [OK] Lixeira esvaziada" -ForegroundColor Green
        } catch {
            Write-Host "  [--] Lixeira ja estava vazia ou indisponivel" -ForegroundColor DarkGray
        }
    }
}

# ----------------------------------------------------------------------------
#  2) Mapeamento dos maiores arquivos
# ----------------------------------------------------------------------------

function Get-MaioresArquivos {
    param([string]$Pasta)

    Write-Titulo "Mapeando os $TopN maiores arquivos (>= $MinTamanhoMB MB) em: $Pasta"
    Write-Host "  (pode demorar dependendo do tamanho da pasta...)" -ForegroundColor DarkGray

    $limite = $MinTamanhoMB * 1MB
    $arquivos = Get-ChildItem -LiteralPath $Pasta -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Length -ge $limite } |
        Sort-Object Length -Descending |
        Select-Object -First $TopN

    if (-not $arquivos) {
        Write-Host "  Nenhum arquivo acima de $MinTamanhoMB MB encontrado." -ForegroundColor Yellow
        return @()
    }

    $i = 0
    $arquivos | ForEach-Object {
        $i++
        $prot = if (Test-CaminhoProtegido $_.FullName) { " [PROTEGIDO]" } else { "" }
        $cor  = if ($prot) { "Yellow" } else { "White" }
        Write-Host ("  {0,3}. {1,10}  {2}{3}" -f $i, (Format-Tamanho $_.Length), $_.FullName, $prot) -ForegroundColor $cor
    }
    return $arquivos
}

# ----------------------------------------------------------------------------
#  3) Exclusao interativa com confirmacao
# ----------------------------------------------------------------------------

function Invoke-ExclusaoInterativa {
    param([System.IO.FileInfo[]]$Arquivos)

    if (-not $Arquivos -or $Arquivos.Count -eq 0) { return }

    Write-Titulo "Exclusao de arquivos (opcional)"
    Write-Host "  Digite os numeros dos arquivos para excluir (ex: 1,3,5)." -ForegroundColor White
    Write-Host "  Pressione ENTER sem digitar nada para NAO excluir nenhum." -ForegroundColor White
    $resposta = Read-Host "  Numeros"

    if ([string]::IsNullOrWhiteSpace($resposta)) {
        Write-Host "  Nenhum arquivo selecionado. Nada foi excluido." -ForegroundColor DarkGray
        return
    }

    $indices = $resposta -split '[,\s]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ }

    foreach ($idx in $indices) {
        if ($idx -lt 1 -or $idx -gt $Arquivos.Count) {
            Write-Host "  [--] Indice invalido: $idx" -ForegroundColor Yellow
            continue
        }
        $arq = $Arquivos[$idx - 1]

        # Travas de seguranca
        if (Test-CaminhoProtegido $arq.FullName) {
            Write-Host "  [BLOQUEADO] $($arq.FullName) esta em pasta protegida do sistema." -ForegroundColor Red
            continue
        }
        if ($ExtensoesCriticas -contains $arq.Extension.ToLower()) {
            Write-Host "  [ATENCAO] $($arq.Name) tem extensao critica ($($arq.Extension))." -ForegroundColor Red
            $conf = Read-Host "    Tem CERTEZA que quer excluir? (digite SIM)"
            if ($conf -ne 'SIM') { Write-Host "    Pulado." -ForegroundColor DarkGray; continue }
        }

        $confirma = Read-Host "  Excluir '$($arq.FullName)' ($(Format-Tamanho $arq.Length))? (s/N)"
        if ($confirma -match '^[sS]') {
            if ($PSCmdlet.ShouldProcess($arq.FullName, "Excluir")) {
                try {
                    $tam = $arq.Length
                    Remove-Item -LiteralPath $arq.FullName -Force -ErrorAction Stop
                    Write-Host "  [OK] Excluido." -ForegroundColor Green
                    Add-Resumo $arq.FullName $tam
                } catch {
                    Write-Host "  [ERRO] $($_.Exception.Message)" -ForegroundColor Red
                }
            }
        } else {
            Write-Host "  Mantido." -ForegroundColor DarkGray
        }
    }
}

# ----------------------------------------------------------------------------
#  Fluxo principal (menu)
# ----------------------------------------------------------------------------

Write-Titulo "VARREDURA E LIMPEZA DO PC"
if ($WhatIfPreference) {
    Write-Host "  *** MODO SIMULACAO (-WhatIf): nada sera apagado de verdade ***" -ForegroundColor Magenta
}

# Aviso de privilegios
$admin = ([Security.Principal.WindowsPrincipal] `
          [Security.Principal.WindowsIdentity]::GetCurrent()
         ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Write-Host "  Dica: rode como Administrador para limpar caches do sistema." -ForegroundColor Yellow
}

do {
    Write-Host ""
    Write-Host "  Escolha uma opcao:" -ForegroundColor Cyan
    Write-Host "    1) Limpar caches e temporarios (seguro)"
    Write-Host "    2) Mapear maiores arquivos + opcao de excluir"
    Write-Host "    3) Fazer tudo (1 e 2)"
    Write-Host "    0) Sair"
    $opcao = Read-Host "  Opcao"

    switch ($opcao) {
        '1' { Invoke-LimpezaTemporarios }
        '2' {
            $pasta = Read-Host "  Qual pasta varrer? (ENTER = $env:USERPROFILE)"
            if ([string]::IsNullOrWhiteSpace($pasta)) { $pasta = $env:USERPROFILE }
            if (Test-Path $pasta) {
                $grandes = Get-MaioresArquivos -Pasta $pasta
                Invoke-ExclusaoInterativa -Arquivos $grandes
            } else {
                Write-Host "  Pasta nao encontrada: $pasta" -ForegroundColor Red
            }
        }
        '3' {
            Invoke-LimpezaTemporarios
            $pasta = Read-Host "  Qual pasta varrer p/ maiores arquivos? (ENTER = $env:USERPROFILE)"
            if ([string]::IsNullOrWhiteSpace($pasta)) { $pasta = $env:USERPROFILE }
            if (Test-Path $pasta) {
                $grandes = Get-MaioresArquivos -Pasta $pasta
                Invoke-ExclusaoInterativa -Arquivos $grandes
            }
        }
        '0' { Write-Host "  Saindo..." -ForegroundColor Cyan }
        default { Write-Host "  Opcao invalida." -ForegroundColor Yellow }
    }
} while ($opcao -ne '0')

Write-Titulo "RESUMO FINAL"
if ($WhatIfPreference) {
    Write-Host "  *** MODO SIMULACAO: os valores abaixo seriam liberados, mas nada foi apagado ***" -ForegroundColor Magenta
}

if ($script:ItensExcluidos.Count -eq 0) {
    Write-Host "  Nada foi limpo ou excluido nesta sessao." -ForegroundColor DarkGray
}
else {
    Write-Host ("  {0} item(ns) processado(s):" -f $script:ItensExcluidos.Count) -ForegroundColor White
    foreach ($it in $script:ItensExcluidos) {
        Write-Host ("    - {0,10}  {1}" -f (Format-Tamanho $it.Bytes), $it.Item) -ForegroundColor Gray
    }
    Write-Host ""
    Write-Host ("  ESPACO TOTAL LIBERADO: {0}" -f (Format-Tamanho $script:TotalLiberado)) -ForegroundColor Green
}

Write-Host ""
Write-Host "  Concluido." -ForegroundColor Green
