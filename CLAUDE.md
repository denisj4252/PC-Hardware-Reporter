# CLAUDE.md — PC Hardware Reporter

## Project Overview

PC Hardware Reporter is a Windows PowerShell utility that collects detailed hardware and OS information via WMI/CIM and generates a self-contained, interactive HTML report (`pc_hardware_report.html`). The README is written in Russian.

## Repository Structure

```
PC-Hardware-Reporter/
├── generate_hardware_report.ps1   # Main script (1842 lines) — collects data & builds HTML
├── generate_hardware_report.bat   # Thin wrapper to invoke the PS1 from cmd.exe or Task Scheduler
└── README.md                      # Project documentation (Russian)
```

There are no external dependencies, no package manager files, no test suite, and no CI/CD configuration.

## Key Files

### `generate_hardware_report.ps1`

The single-file PowerShell script. It is divided into three logical sections:

1. **Parameters & setup** (lines 1–18): Declares `-OutputPath` (string) and `-NoOpen` (switch) parameters. Sets `Set-StrictMode -Version Latest` and `$ErrorActionPreference = 'Stop'`. Resolves and creates the output directory before writing anything.

2. **Helper functions** (lines 20–542): Pure utility/formatting functions with no side effects. All follow the `Verb-Noun` PowerShell convention:

   | Function | Purpose |
   |---|---|
   | `Encode-Html` | HTML-escapes a string |
   | `Get-SafeValue` | Returns a default (`N/A`) when value is null/empty |
   | `Format-Bytes` | Converts bytes to human-readable size (binary, e.g. GB) |
   | `Format-Percent` | Computes a percentage string |
   | `Format-TimeSpan` | Formats a `TimeSpan` as `#d #h #m` |
   | `Format-Boolean` | Maps a bool to configurable true/false text |
   | `Format-ClockSpeed` | Converts MHz → GHz string |
   | `Format-BitsPerSecond` | Converts bps → human-readable (decimal, e.g. Mbps) |
   | `Format-Voltage` | Converts millivolts → volts string |
   | `Format-DateTime` | Normalizes any date to `yyyy-MM-dd HH:mm:ss` |
   | `Get-MemoryFormFactorName` | Decodes WMI form-factor integer codes |
   | `Get-MemoryTypeName` | Decodes WMI memory type codes (DDR4, DDR5, etc.) |
   | `Resolve-MemoryTypeName` | Picks best type name across multiple WMI fields |
   | `Get-SanitizedSerial` | Strips OEM placeholder serials ("TOBEFILLEDBYOEM", etc.) |
   | `ConvertFrom-WmiCharArray` | Converts `UInt16[]` char arrays (monitor IDs) to strings |
   | `Convert-FromDmtfDate` | Parses DMTF datetime strings into `[datetime]` |
   | `Get-BatteryStatusName` | Decodes battery status codes |
   | `Get-BatteryChemistryName` | Decodes battery chemistry codes |
   | `Get-ChassisTypeName` | Decodes chassis type codes |
   | `Get-PCSystemTypeName` | Decodes PC system type codes |
   | `Get-NetworkStatusName` | Decodes network adapter status codes |
   | `Get-Enclosure*Name` | Decodes enclosure state/security/battery codes |
   | `Get-CimPathValue` | Safe property accessor for CIM objects |
   | `ConvertTo-HtmlValue` | Converts a value to HTML (handles lists, null → muted N/A) |

3. **Data collection & HTML generation** (lines 544–end): Queries CIM classes, builds summary cards and detail sections, then writes the full HTML document to `$OutputPath`. Optionally opens the file in the default browser unless `-NoOpen` is set.

### `generate_hardware_report.bat`

Minimal batch wrapper. Parses two optional arguments:
- Positional arg 1: output path (defaults to `<script_dir>\pc_hardware_report.html`)
- `--open` / `-open` flag: passes `-Open` to the PS1 to force browser launch

Locates `powershell.exe` at `%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe` with a fallback to PATH. Always passes `-NoProfile -ExecutionPolicy Bypass`.

## CIM/WMI Classes Used

```
Win32_OperatingSystem       Win32_ComputerSystem        Win32_BIOS
Win32_BaseBoard             Win32_Processor             Win32_VideoController
Win32_PhysicalMemory        Win32_LogicalDisk           Win32_DiskDrive
Win32_DiskPartition         Win32_LogicalDiskToPartition Win32_NetworkAdapterConfiguration
Win32_NetworkAdapter        Win32_SoundDevice           Win32_DesktopMonitor
Win32_Battery               Win32_Keyboard              Win32_PointingDevice
Win32_Printer               Win32_CDROMDrive            Win32_USBController
Win32_USBHub                Win32_PageFileUsage         Win32_SystemEnclosure
Win32_ComputerSystemProduct root\wmi::WmiMonitorID      root\wmi::WmiMonitorBasicDisplayParams
```

All queries are wrapped in `try/catch` so a missing or inaccessible class degrades gracefully to `$null` or `@()`.

## Script Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `-OutputPath` | `string` | `<script_dir>\pc_hardware_report.html` | Full or relative path for the output HTML file. Parent directory is created automatically. |
| `-NoOpen` | `switch` | `$false` | Suppress automatic browser launch after generation. |

The BAT wrapper exposes a compatible but slightly different interface:
- First positional arg → `-OutputPath`
- `--open` / `-open` flag → removes `-NoOpen` (browser opens)

## Development Conventions

### PowerShell Style
- **Strict mode** is always on (`Set-StrictMode -Version Latest`).
- **Error action** is `Stop` — any unhandled exception aborts the script.
- All functions follow the `Verb-Noun` naming convention and declare `param()` blocks.
- Nullable numeric parameters use `[Nullable[Double]]` or `[Nullable[Int32]]` types.
- Guard clauses (`if ($null -eq ...) { return ... }`) are used at the top of every function.
- String formatting uses PowerShell format strings: `"{0:N2}" -f $value`.
- HTML is built by string concatenation (no template engine or external library).

### Error Handling
- Each `Get-CimInstance` call is individually wrapped in `try/catch` so a failing query never aborts the whole report.
- The helper functions return safe defaults (`'N/A'`, `$null`) rather than throwing.

### HTML Report Conventions
- `Encode-Html` must be called on every user-derived string before embedding in HTML to prevent XSS-like corruption.
- `ConvertTo-HtmlValue` renders `$null` / empty values with `<span class="muted">N/A</span>`.
- Lists of items render as `<ul class='value-list'>`.

## Running the Script

```powershell
# Basic — generates report next to the script and opens in browser
.\generate_hardware_report.ps1

# Custom output path, suppress browser launch
.\generate_hardware_report.ps1 -OutputPath "C:\Reports\my_pc.html" -NoOpen

# Via the batch wrapper
generate_hardware_report.bat "C:\Reports\my_pc.html" --open
```

Requires Windows 10/11 or Windows Server with WMI/CIM enabled and PowerShell 5.1+. Some CIM classes (sensor data, certain serial numbers) may require elevated privileges.

## What the Output Contains

The generated `pc_hardware_report.html` is fully self-contained (no external assets):
- Summary cards for CPU, GPU, RAM, storage, and system identity — each links to the detail section.
- Detail sections with property/value tables for every hardware category.
- **Copy** buttons on each section (clipboard API).
- **Export TXT** button that downloads a timestamped plain-text version.
- Interactive table-of-contents with scroll-highlight on the active section.

## Notes for AI Assistants

- **Windows-only**: The script cannot run on Linux/macOS. Do not suggest cross-platform changes unless explicitly asked.
- **No tests**: There is no test framework. Manual testing on a real Windows machine is the only verification path.
- **Single-file design**: The entire report pipeline lives in `generate_hardware_report.ps1`. Keep it that way unless there is a strong reason to split.
- **Graceful degradation**: Always wrap new `Get-CimInstance` calls in `try/catch`. Missing hardware categories should not abort the script.
- **Serial number sanitization**: Use `Get-SanitizedSerial` when exposing any serial number; never embed raw WMI serial strings directly.
- **HTML safety**: Always pass user-derived strings through `Encode-Html` before inserting into HTML output.
- **README language**: The README is intentionally in Russian. Do not translate it unless explicitly asked.
