#requires -Version 5.1
<#
.SYNOPSIS
    安装 Windows x86_64 离线工具包与 Tree-sitter 解析器。

.DESCRIPTION
    从 vendor/offline/windows-x86_64 读取离线归档，安装到
    Neovim 的 stdpath("data")/tools 和 stdpath("data")/site。
    不需要 nvim-treesitter 插件，也不访问网络。

.PARAMETER Force
    工具目录已存在时，先备份旧目录再安装。

.PARAMETER Help
    显示帮助。
#>
[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$Help
)

$ErrorActionPreference = 'Stop'

function Write-Info {
    param([string]$Message)
    Write-Host "[offline] $Message"
}

function Write-Ok {
    param([string]$Message)
    Write-Host "[ok]      $Message"
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[warn]    $Message" -ForegroundColor Yellow
}

function Fail {
    param([string]$Message)
    throw $Message
}

function Get-NvimDataDir {
    if (-not [string]::IsNullOrWhiteSpace($env:XDG_DATA_HOME)) {
        return (Join-Path $env:XDG_DATA_HOME 'nvim')
    }
    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        return (Join-Path $env:LOCALAPPDATA 'nvim-data')
    }
    if (-not [string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
        return (Join-Path (Join-Path (Join-Path $env:USERPROFILE 'AppData') 'Local') 'nvim-data')
    }
    Fail '无法确定 Neovim 数据目录，请设置 LOCALAPPDATA 或 XDG_DATA_HOME。'
}

if ($Help) {
    Write-Host '用法: install-binaries-offline.ps1 [-Force]'
    Write-Host ''
    Write-Host '  -Force  工具目录已存在时先备份旧目录再安装'
    Write-Host '  -Help   显示本帮助'
    exit 0
}

$CombinedZip = $null
$WorkDir = $null

try {
    if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
        Fail '当前脚本只支持 Windows x86_64。'
    }

    $DataDir = Get-NvimDataDir
    $ToolsDir = if (-not [string]::IsNullOrWhiteSpace($env:NVIM_TOOLS_DIR)) {
        $env:NVIM_TOOLS_DIR.TrimEnd([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)
    } else {
        Join-Path $DataDir 'tools'
    }
    $ToolsDir = [System.IO.Path]::GetFullPath($ToolsDir)
    $SiteDir = Join-Path $DataDir 'site'

    $RootDir = Split-Path -Parent $PSScriptRoot
    $OfflineDir = Join-Path (Join-Path $RootDir 'vendor') 'offline'
    $BundleDir = Join-Path $OfflineDir 'windows-x86_64'
    $ParserDir = Join-Path (Join-Path $OfflineDir 'parsers') 'windows-x86_64'
    $ShaFile = Join-Path $BundleDir 'tools.zip.sha256'
    $SingleZip = Join-Path $BundleDir 'tools.zip'

    if (-not (Test-Path -LiteralPath $BundleDir -PathType Container)) {
        Fail ("未找到 Windows 离线包目录: $BundleDir`n" +
            '请在联网环境先执行：git -C vendor/offline fetch origin windows-x86_64; ' +
            'git -C vendor/offline checkout windows-x86_64')
    }
    if (-not (Test-Path -LiteralPath $ParserDir -PathType Container)) {
        Fail "未找到 Windows Tree-sitter 解析器目录: $ParserDir"
    }
    if (-not (Test-Path -LiteralPath $ShaFile -PathType Leaf)) {
        Fail "缺少离线包校验文件: $ShaFile"
    }

    $PartFiles = @(Get-ChildItem -LiteralPath $BundleDir -Filter 'tools.zip.part-*' -File | Sort-Object Name)
    if ($PartFiles.Count -eq 0 -and -not (Test-Path -LiteralPath $SingleZip -PathType Leaf)) {
        Fail "离线包中缺少 tools.zip.part-* 或 tools.zip: $BundleDir"
    }

    if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
        Write-Warn 'PATH 中未找到 Node.js；prettier / pyright / JSON LSP / YAML LSP 需要 Node.js >= 18。'
    }
    if (-not (Get-Command python -ErrorAction SilentlyContinue) -and -not (Get-Command py -ErrorAction SilentlyContinue)) {
        Write-Warn 'PATH 中未找到 Python；black / pytest / debugpy-adapter / xmlformat 需要 Python >= 3.10。'
    }

    $HashLine = Get-Content -LiteralPath $ShaFile -TotalCount 1
    if ([string]::IsNullOrWhiteSpace($HashLine)) {
        Fail "离线包校验文件为空: $ShaFile"
    }
    $ExpectedHash = (($HashLine.Trim() -split '\s+')[0]).ToLowerInvariant()

    if ((Test-Path -LiteralPath $ToolsDir) -and -not $Force) {
        Fail "目标工具目录已存在: $ToolsDir。使用 -Force 会先备份旧目录再替换。"
    }

    $ToolsParent = Split-Path -Parent $ToolsDir
    if ([string]::IsNullOrWhiteSpace($ToolsParent)) {
        Fail "无法确定工具目录的父目录: $ToolsDir"
    }
    New-Item -ItemType Directory -Force -Path $ToolsParent | Out-Null
    $WorkDir = Join-Path $ToolsParent ('.nvim-tools-install-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null

    if ($PartFiles.Count -gt 0) {
        Write-Info "校验并拼接离线包（$($PartFiles.Count) 个分片）"
        $CombinedZip = Join-Path $ToolsParent ('.nvim-tools-' + [Guid]::NewGuid().ToString('N') + '.zip')
        $outStream = [System.IO.File]::Open($CombinedZip, [System.IO.FileMode]::Create)
        try {
            foreach ($part in $PartFiles) {
                $inStream = [System.IO.File]::OpenRead($part.FullName)
                try {
                    $inStream.CopyTo($outStream)
                } finally {
                    $inStream.Dispose()
                }
            }
        } finally {
            $outStream.Dispose()
        }
        $ArchiveToUse = $CombinedZip
    } else {
        $ArchiveToUse = $SingleZip
    }

    $ActualHash = (Get-FileHash -LiteralPath $ArchiveToUse -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($ActualHash -ne $ExpectedHash) {
        Fail "离线包 SHA256 校验失败：期望 $ExpectedHash，实际 $ActualHash"
    }
    Write-Ok '离线包 SHA256 校验通过'

    Write-Info '解压离线包'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($ArchiveToUse, $WorkDir)

    foreach ($dirName in @('licenses', 'sources')) {
        $srcDir = Join-Path $OfflineDir $dirName
        $dstDir = Join-Path $WorkDir $dirName
        if (Test-Path -LiteralPath $srcDir -PathType Container) {
            if (Test-Path -LiteralPath $dstDir) {
                Remove-Item -LiteralPath $dstDir -Recurse -Force
            }
            Copy-Item -LiteralPath $srcDir -Destination $dstDir -Recurse -Force
        }
    }
    $srcNotice = Join-Path $OfflineDir 'THIRD_PARTY_NOTICES.md'
    if (Test-Path -LiteralPath $srcNotice -PathType Leaf) {
        Copy-Item -LiteralPath $srcNotice -Destination (Join-Path $WorkDir 'THIRD_PARTY_NOTICES.md') -Force
    }
    Copy-Item -LiteralPath (Join-Path $BundleDir 'versions.txt') -Destination (Join-Path $WorkDir 'VERSIONS.txt') -Force

    $ExpectedBin = @(
        'black.cmd',
        'clang-format.exe',
        'clangd.cmd',
        'debugpy-adapter.cmd',
        'fd.exe',
        'jq.exe',
        'lazygit.exe',
        'lua-language-server.cmd',
        'prettier.cmd',
        'pyright-langserver.cmd',
        'pyright.cmd',
        'pytest.cmd',
        'rg.exe',
        'ruff.exe',
        'shfmt.exe',
        'stylua.exe',
        'taplo.exe',
        'typos-lsp.exe',
        'vscode-json-language-server.cmd',
        'xmlformat.cmd',
        'yaml-language-server.cmd'
    )
    $WorkBin = Join-Path $WorkDir 'bin'
    foreach ($name in $ExpectedBin) {
        if (-not (Test-Path -LiteralPath (Join-Path $WorkBin $name) -PathType Leaf)) {
            Fail "离线包缺少文件: bin/$name"
        }
    }

    $BackupDir = $null
    if (Test-Path -LiteralPath $ToolsDir) {
        if (-not $Force) {
            Fail "目标工具目录已存在: $ToolsDir。使用 -Force 会先备份旧目录再替换。"
        }
        $BackupDir = "$ToolsDir.bak.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        if (Test-Path -LiteralPath $BackupDir) {
            $BackupDir = "$BackupDir-$([Guid]::NewGuid().ToString('N').Substring(0, 8))"
        }
        Move-Item -LiteralPath $ToolsDir -Destination $BackupDir
        Write-Info "已备份旧工具目录到 $BackupDir"
    }

    Move-Item -LiteralPath $WorkDir -Destination $ToolsDir
    $WorkDir = $null

    Write-Info '安装 Tree-sitter 解析器'
    $ParserLanguages = @('lua', 'python', 'c', 'cpp', 'bash', 'json', 'markdown', 'markdown_inline', 'java', 'yaml', 'xml', 'dtd')
    $ParserBinSrc = Join-Path $ParserDir 'parser'
    $ParserInfoSrc = Join-Path $ParserDir 'parser-info'
    $ParserQueriesSrc = Join-Path $ParserDir 'queries'
    foreach ($lang in $ParserLanguages) {
        if (-not (Test-Path -LiteralPath (Join-Path $ParserBinSrc "$lang.dll") -PathType Leaf)) {
            Fail "离线包缺少 Tree-sitter 解析器: $lang.dll"
        }
        if (-not (Test-Path -LiteralPath (Join-Path $ParserInfoSrc "$lang.revision") -PathType Leaf)) {
            Fail "离线包缺少 parser revision: $lang.revision"
        }
        if (-not (Test-Path -LiteralPath (Join-Path $ParserQueriesSrc $lang) -PathType Container)) {
            Fail "离线包缺少 Tree-sitter queries: $lang"
        }
    }

    New-Item -ItemType Directory -Force -Path $SiteDir | Out-Null
    $SiteParser = Join-Path $SiteDir 'parser'
    $SiteParserInfo = Join-Path $SiteDir 'parser-info'
    $SiteQueries = Join-Path $SiteDir 'queries'
    foreach ($siteSubDir in @($SiteParser, $SiteParserInfo, $SiteQueries)) {
        New-Item -ItemType Directory -Force -Path $siteSubDir | Out-Null
    }

    foreach ($lang in $ParserLanguages) {
        Copy-Item -LiteralPath (Join-Path $ParserBinSrc "$lang.dll") -Destination (Join-Path $SiteParser "$lang.dll") -Force
        Copy-Item -LiteralPath (Join-Path $ParserInfoSrc "$lang.revision") -Destination (Join-Path $SiteParserInfo "$lang.revision") -Force
        $queriesDst = Join-Path $SiteQueries $lang
        if (Test-Path -LiteralPath $queriesDst) {
            Remove-Item -LiteralPath $queriesDst -Recurse -Force
        }
        Copy-Item -LiteralPath (Join-Path $ParserQueriesSrc $lang) -Destination $queriesDst -Recurse -Force
    }
    Copy-Item -LiteralPath (Join-Path $ParserDir 'versions.txt') -Destination (Join-Path $SiteParserInfo 'treesitter-versions.txt') -Force

    Write-Info "安装完成: $ToolsDir"
    Write-Info "Tree-sitter 解析器已安装: $SiteDir（$($ParserLanguages.Count) 个解析器）"
    Write-Info "许可证与第三方声明位于 $(Join-Path $ToolsDir 'licenses') 和 $(Join-Path $ToolsDir 'THIRD_PARTY_NOTICES.md')"
    Write-Info '重启 Neovim 后，lua/config/path.lua 会自动把工具目录的 bin 加入 PATH。'
    if ($BackupDir) {
        Write-Info "旧工具目录备份: $BackupDir"
    }
} catch {
    Write-Host "[error]   $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    if ($CombinedZip -and (Test-Path -LiteralPath $CombinedZip)) {
        Remove-Item -LiteralPath $CombinedZip -Force -ErrorAction SilentlyContinue
    }
    if ($WorkDir -and (Test-Path -LiteralPath $WorkDir)) {
        Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
