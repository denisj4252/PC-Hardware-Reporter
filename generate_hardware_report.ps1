param(
    [string]$OutputPath = $(if ($PSCommandPath) { Join-Path -Path (Split-Path -Parent $PSCommandPath) -ChildPath 'pc_hardware_report.html' } else { Join-Path -Path (Get-Location) -ChildPath 'pc_hardware_report.html' }),
    [switch]$NoOpen
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Ensure output directory exists
$scriptDir = if ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { Get-Location }
if (-not $OutputPath) {
    $OutputPath = Join-Path -Path $scriptDir -ChildPath 'pc_hardware_report.html'
}
$OutputPath = [System.IO.Path]::GetFullPath($OutputPath)
$destinationDirectory = [System.IO.Path]::GetDirectoryName($OutputPath)
if (-not [string]::IsNullOrWhiteSpace($destinationDirectory) -and -not (Test-Path -LiteralPath $destinationDirectory)) {
    [System.IO.Directory]::CreateDirectory($destinationDirectory) | Out-Null
}

function Encode-Html {
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    $encoded = $Text.Replace('&', '&amp;')
    $encoded = $encoded.Replace('<', '&lt;')
    $encoded = $encoded.Replace('>', '&gt;')
    $encoded = $encoded.Replace('"', '&quot;')
    return $encoded.Replace("'", '&#39;')
}

function Get-SafeValue {
    param(
        $Value,
        $Default = 'N/A'
    )

    if ($null -eq $Value) {
        return $Default
    }

    if ($Value -is [string]) {
        if ([string]::IsNullOrWhiteSpace($Value)) {
            return $Default
        }

        return $Value
    }

    return $Value.ToString()
}

function Format-Bytes {
    param(
        [Nullable[Double]]$Bytes
    )

    if ($null -eq $Bytes -or $Bytes -le 0) { return 'N/A' }

    $units = @('B','KB','MB','GB','TB','PB','EB')
    $value = [double]$Bytes
    $index = 0

    while ($value -ge 1024 -and $index -lt ($units.Count - 1)) {
        $value /= 1024
        $index++
    }

    return "{0:N2} {1}" -f $value, $units[$index]
}

function Format-Percent {
    param(
        [Nullable[Double]]$Value,
        [Nullable[Double]]$Total
    )

    if ($null -eq $Value -or $null -eq $Total -or $Total -le 0) { return 'N/A' }
    return "{0:P1}" -f ($Value / $Total)
}

function Format-TimeSpan {
    param([TimeSpan]$Span)

    if ($null -eq $Span) { return 'N/A' }

    $parts = @()
    if ($Span.Days -ne 0) { $parts += "$($Span.Days)d" }
    if ($Span.Hours -ne 0) { $parts += "$($Span.Hours)h" }
    if ($Span.Minutes -ne 0) { $parts += "$($Span.Minutes)m" }
    if ($parts.Count -eq 0) { $parts += "$([math]::Round($Span.TotalSeconds))s" }

    return $parts -join ' '
}

function Format-Boolean {
    param(
        $Value,
        [string]$TrueText = 'Yes',
        [string]$FalseText = 'No'
    )

    if ($null -eq $Value) { return 'N/A' }

    if ([bool]$Value) {
        return $TrueText
    }

    return $FalseText
}

function Format-ClockSpeed {
    param([Nullable[Double]]$MHz)

    if ($null -eq $MHz -or $MHz -le 0) { return 'N/A' }
    return "{0:N2} GHz" -f ($MHz / 1000)
}

function Format-BitsPerSecond {
    param([Nullable[Double]]$BitsPerSecond)

    if ($null -eq $BitsPerSecond -or $BitsPerSecond -le 0) { return 'N/A' }

    $units = @('bps', 'Kbps', 'Mbps', 'Gbps', 'Tbps', 'Pbps')
    $value = [double]$BitsPerSecond
    $index = 0

    while ($value -ge 1000 -and $index -lt ($units.Count - 1)) {
        $value /= 1000
        $index++
    }

    return "{0:N2} {1}" -f $value, $units[$index]
}

function Format-Voltage {
    param([Nullable[Double]]$Millivolts)

    if ($null -eq $Millivolts -or $Millivolts -le 0) { return $null }

    $volts = [double]$Millivolts / 1000
    return "{0:N2} V" -f $volts
}

function Get-MemoryFormFactorName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        0 { 'Unknown' }
        1 { 'Other' }
        2 { 'SIP' }
        3 { 'DIP' }
        4 { 'ZIP' }
        5 { 'SOJ' }
        6 { 'Proprietary' }
        7 { 'SIMM' }
        8 { 'DIMM' }
        9 { 'TSOP' }
        10 { 'PGA' }
        11 { 'RIMM' }
        12 { 'SODIMM' }
        13 { 'SRIMM' }
        14 { 'SMD' }
        15 { 'SSMP' }
        16 { 'QFP' }
        17 { 'TQFP' }
        18 { 'SOIC' }
        19 { 'LCC' }
        20 { 'PLCC' }
        21 { 'BGA' }
        22 { 'FPBGA' }
        23 { 'LGA' }
        24 { 'FB-DIMM' }
        default { "Form Factor $Code" }
    }
}

function Get-MemoryTypeName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        0 { 'Unknown' }
        1 { 'Other' }
        2 { 'DRAM' }
        3 { 'Synchronous DRAM' }
        4 { 'Cache DRAM' }
        5 { 'EDO' }
        6 { 'EDRAM' }
        7 { 'VRAM' }
        8 { 'SRAM' }
        9 { 'RAM' }
        10 { 'ROM' }
        11 { 'Flash' }
        12 { 'EEPROM' }
        13 { 'FEPROM' }
        14 { 'EPROM' }
        15 { 'CDRAM' }
        16 { '3DRAM' }
        17 { 'SDRAM' }
        18 { 'SGRAM' }
        19 { 'RDRAM' }
        20 { 'DDR' }
        21 { 'DDR2' }
        22 { 'DDR2 FB-DIMM' }
        23 { 'Reserved' }
        24 { 'DDR3' }
        25 { 'FBD2' }
        26 { 'DDR4' }
        27 { 'LPDDR' }
        28 { 'LPDDR2' }
        29 { 'LPDDR3' }
        30 { 'LPDDR4' }
        31 { 'Logical Nonvolatile' }
        32 { 'HBM' }
        33 { 'HBM2' }
        34 { 'DDR5' }
        default { "Memory Type $Code" }
    }
}

function Resolve-MemoryTypeName {
    param($Module)

    if (-not $Module) { return $null }

    $candidates = @()
    if ($Module.PSObject.Properties['SMBIOSMemoryType']) { $candidates += $Module.SMBIOSMemoryType }
    if ($Module.PSObject.Properties['MemoryType']) { $candidates += $Module.MemoryType }
    if ($Module.PSObject.Properties['MemoryTypeEx']) { $candidates += $Module.MemoryTypeEx }

    $fallback = $null
    foreach ($code in $candidates) {
        if ($null -eq $code) { continue }
        $name = Get-MemoryTypeName $code
        if (-not $name) { continue }
        if ($name -notin @('Unknown','Other')) { return $name }
        if (-not $fallback) { $fallback = $name }
    }

    return $fallback
}

function Get-SanitizedSerial {
    param([string]$Value)

    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }

    $sanitized = $Value.Trim()
    $sanitized = $sanitized -replace '[\u0000-\u001F]', ''
    $sanitized = $sanitized -replace '\s+', ''

    if ([string]::IsNullOrWhiteSpace($sanitized)) { return $null }

    $normalized = $sanitized.ToUpperInvariant()

    if ($normalized -match '^(0+|F+)$') { return $null }

    $placeholderSerials = @(
        'TOBEFILLEDBYOEM',
        'TOBEFILLEDBYO.E.M.',
        'TBD',
        'DEFAULTSTRING',
        'UNKNOWN',
        'UNDEFINED',
        'NOTAPPLICABLE',
        'NONE',
        'N/A',
        'NA'
    )

    if ($placeholderSerials -contains $normalized) { return $null }

    return $normalized
}

function ConvertFrom-WmiCharArray {
    param([UInt16[]]$Chars)

    if (-not $Chars -or $Chars.Count -eq 0) { return $null }

    $builder = New-Object System.Text.StringBuilder
    foreach ($code in $Chars) {
        if ($code -eq 0) { continue }
        [void]$builder.Append([char]$code)
    }

    $result = $builder.ToString().Trim()
    if ([string]::IsNullOrWhiteSpace($result)) { return $null }

    return $result
}

function Convert-FromDmtfDate {
    param($Dmtf)

    if ($null -eq $Dmtf) { return $null }

    if ($Dmtf -is [datetime]) {
        return [datetime]$Dmtf
    }

    $value = $Dmtf.ToString()
    if ([string]::IsNullOrWhiteSpace($value)) { return $null }

    try {
        return [System.Management.ManagementDateTimeConverter]::ToDateTime($value)
    } catch {
        return $null
    }
}

function Format-DateTime {
    param($Date)

    if ($null -eq $Date) { return 'N/A' }

    if ($Date -is [datetime]) {
        return $Date.ToString('yyyy-MM-dd HH:mm:ss')
    }

    try {
        return ([datetime]$Date).ToString('yyyy-MM-dd HH:mm:ss')
    } catch {
        return Get-SafeValue $Date
    }
}

function Get-BatteryStatusName {
    param([Nullable[Int32]]$Status)

    if ($null -eq $Status) { return $null }

    switch ($Status) {
        1 { 'Other' }
        2 { 'Unknown' }
        3 { 'Fully Charged' }
        4 { 'Low' }
        5 { 'Critical' }
        6 { 'Charging' }
        7 { 'Charging (High)' }
        8 { 'Charging (Low)' }
        9 { 'Charging (Critical)' }
        10 { 'Undefined' }
        11 { 'Partially Charged' }
        12 { 'Learning' }
        13 { 'Discharging' }
        14 { 'Charging & Discharging' }
        15 { 'Power Save' }
        16 { 'Power Save (Low)' }
        17 { 'Device Offline' }
        default { "Status $Status" }
    }
}

function Get-BatteryChemistryName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        1 { 'Other' }
        2 { 'Unknown' }
        3 { 'Lead Acid' }
        4 { 'Nickel Cadmium' }
        5 { 'Nickel Metal Hydride' }
        6 { 'Lithium-ion' }
        7 { 'Zinc Air' }
        8 { 'Lithium-Polymer' }
        default { "Chemistry $Code" }
    }
}

function Get-ChassisTypeName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        1 { 'Other' }
        2 { 'Unknown' }
        3 { 'Desktop' }
        4 { 'Low Profile Desktop' }
        5 { 'Pizza Box' }
        6 { 'Mini Tower' }
        7 { 'Tower' }
        8 { 'Portable' }
        9 { 'Laptop' }
        10 { 'Notebook' }
        11 { 'Handheld' }
        12 { 'Docking Station' }
        13 { 'All-in-One' }
        14 { 'Sub-Notebook' }
        15 { 'Space-Saving' }
        16 { 'Lunch Box' }
        17 { 'Main System Chassis' }
        18 { 'Expansion Chassis' }
        19 { 'Sub-Chassis' }
        20 { 'Bus Expansion Chassis' }
        21 { 'Peripheral Chassis' }
        22 { 'Storage Chassis' }
        23 { 'Rack Mount Chassis' }
        24 { 'Sealed-Case PC' }
        25 { 'Multi-System' }
        26 { 'Compact PCI' }
        27 { 'Advanced TCA' }
        28 { 'Blade' }
        29 { 'Blade Enclosure' }
        30 { 'Tablet' }
        31 { 'Convertible' }
        32 { 'Detachable' }
        33 { 'IoT Gateway' }
        34 { 'Embedded PC' }
        35 { 'Mini PC' }
        36 { 'Stick PC' }
        default { "Chassis $Code" }
    }
}

function Get-PCSystemTypeName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        0 { 'Unspecified' }
        1 { 'Desktop' }
        2 { 'Mobile' }
        3 { 'Workstation' }
        4 { 'Enterprise Server' }
        5 { 'SOHO Server' }
        6 { 'Appliance PC' }
        7 { 'Performance Server' }
        8 { 'Maximum' }
        9 { 'Blade' }
        10 { 'Tablet' }
        11 { 'Convertible' }
        12 { 'Detachable' }
        13 { 'IoT Gateway' }
        14 { 'Embedded PC' }
        15 { 'Mini PC' }
        default { "Type $Code" }
    }
}

function Get-NetworkStatusName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        0 { 'Disconnected' }
        1 { 'Connecting' }
        2 { 'Connected' }
        3 { 'Disconnecting' }
        4 { 'Hardware Not Present' }
        5 { 'Hardware Disabled' }
        6 { 'Hardware Malfunction' }
        7 { 'Media Disconnected' }
        8 { 'Authenticating' }
        9 { 'Authentication Succeeded' }
        10 { 'Authentication Failed' }
        11 { 'Invalid Address' }
        12 { 'Credentials Required' }
        default { "Status $Code" }
    }
}

function Get-EnclosureStateName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        1 { 'Other' }
        2 { 'Unknown' }
        3 { 'Safe' }
        4 { 'Warning' }
        5 { 'Critical' }
        6 { 'Non-recoverable' }
        default { "State $Code" }
    }
}

function Get-EnclosureSecurityStatusName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        1 { 'Other' }
        2 { 'Unknown' }
        3 { 'None' }
        4 { 'External Interface Locked' }
        5 { 'External Interface Enabled' }
        default { "Security $Code" }
    }
}

function Get-EnclosureBatteryStatusName {
    param([Nullable[Int32]]$Code)

    if ($null -eq $Code) { return $null }

    switch ($Code) {
        1 { 'Other' }
        2 { 'Unknown' }
        3 { 'OK' }
        4 { 'Degraded' }
        5 { 'Failed' }
        6 { 'Missing' }
        default { "Battery $Code" }
    }
}

function Get-CimPathValue {
    param([string]$CimPath, [string]$Property)
    if ([string]::IsNullOrWhiteSpace($CimPath) -or [string]::IsNullOrWhiteSpace($Property)) { return $null }
    $pattern = [string]::Format('{0}="([^"]+)"', [regex]::Escape($Property))
    $match = [regex]::Match($CimPath, $pattern)
    if ($match.Success) { return $match.Groups[1].Value }
    return $null
}

function ConvertTo-HtmlValue {
    param($Value)
    if ($null -eq $Value) { return '<span class="muted">N/A</span>' }
    if ($Value -is [string]) {
        if ([string]::IsNullOrWhiteSpace($Value)) { return '<span class="muted">N/A</span>' }
        return "<span>$(Encode-Html $Value)</span>"
    }
    if ($Value -is [System.Collections.IEnumerable] -and -not ($Value -is [hashtable]) -and -not ($Value -is [pscustomobject])) {
        $items = foreach ($item in $Value) {
            if ($null -eq $item) { continue }
            "<li>$(Encode-Html (Get-SafeValue $item))</li>"
        }
        if (-not $items) { return '<span class="muted">N/A</span>' }
        return "<ul class='value-list'>$(($items -join ''))</ul>"
    }
    return "<span>$(Encode-Html (Get-SafeValue $Value))</span>"
}

# Collect hardware information
$now = Get-Date
$timestampDisplay = $now.ToString('yyyy-MM-dd HH:mm:ss')
$timestampFileFragment = $now.ToString('yyyyMMdd_HHmmss')
Write-Host 'Collecting system information...'

try { $os = Get-CimInstance Win32_OperatingSystem } catch { $os = $null }
try { $computer = Get-CimInstance Win32_ComputerSystem } catch { $computer = $null }
try { $bios = Get-CimInstance Win32_BIOS } catch { $bios = $null }
try { $baseboard = Get-CimInstance Win32_BaseBoard } catch { $baseboard = $null }
try { $processors = Get-CimInstance Win32_Processor } catch { $processors = @() }
try { $gpus = Get-CimInstance Win32_VideoController } catch { $gpus = @() }
try { $ramModules = Get-CimInstance Win32_PhysicalMemory } catch { $ramModules = @() }
try { $logicalDisks = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' } catch { $logicalDisks = @() }
try { $diskDrives = Get-CimInstance Win32_DiskDrive } catch { $diskDrives = @() }
try { $networkAdapters = Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' } catch { $networkAdapters = @() }
try { $networkAdaptersAll = Get-CimInstance Win32_NetworkAdapter } catch { $networkAdaptersAll = @() }
try { $soundDevices = Get-CimInstance Win32_SoundDevice } catch { $soundDevices = @() }
try { $desktopMonitors = Get-CimInstance Win32_DesktopMonitor } catch { $desktopMonitors = @() }
try { $monitorIdentitiesRaw = Get-CimInstance -Namespace 'root\wmi' -ClassName WmiMonitorID } catch { $monitorIdentitiesRaw = @() }
try { $monitorParamsRaw = Get-CimInstance -Namespace 'root\wmi' -ClassName WmiMonitorBasicDisplayParams } catch { $monitorParamsRaw = @() }
try { $batteries = Get-CimInstance Win32_Battery } catch { $batteries = @() }
try { $keyboards = Get-CimInstance Win32_Keyboard } catch { $keyboards = @() }
try { $pointingDevices = Get-CimInstance Win32_PointingDevice } catch { $pointingDevices = @() }
try { $printers = Get-CimInstance Win32_Printer } catch { $printers = @() }
try { $cdromDrives = Get-CimInstance Win32_CDROMDrive } catch { $cdromDrives = @() }
try { $usbControllers = Get-CimInstance Win32_USBController } catch { $usbControllers = @() }
try { $usbHubs = Get-CimInstance Win32_USBHub } catch { $usbHubs = @() }
try { $diskPartitions = Get-CimInstance Win32_DiskPartition } catch { $diskPartitions = @() }
try { $logicalToPartitions = Get-CimInstance Win32_LogicalDiskToPartition } catch { $logicalToPartitions = @() }
try { $pageFiles = Get-CimInstance Win32_PageFileUsage } catch { $pageFiles = @() }
try { $systemEnclosures = Get-CimInstance Win32_SystemEnclosure } catch { $systemEnclosures = @() }
try { $computerSystemProduct = Get-CimInstance Win32_ComputerSystemProduct } catch { $computerSystemProduct = $null }

$processorList = @($processors)
$primaryCpu = if ($processorList.Count -gt 0) { $processorList[0] } else { $null }
$cpuName = Get-SafeValue -Value $primaryCpu.Name -Default 'Unknown Processor'
$osName = if ($os) { Get-SafeValue -Value $os.Caption -Default 'Unknown OS' } else { 'Unknown OS' }
$computerMfg = if ($computer) { Get-SafeValue -Value $computer.Manufacturer -Default 'Unknown Manufacturer' } else { 'Unknown Manufacturer' }
$computerModel = if ($computer) { Get-SafeValue -Value $computer.Model -Default 'Unknown Model' } else { 'Unknown Model' }

$totalRamBytes = if ($computer -and $computer.TotalPhysicalMemory) {
    [double]$computer.TotalPhysicalMemory
} elseif ($ramModules) {
    ($ramModules | Measure-Object -Property Capacity -Sum).Sum
} else {
    0
}

$totalStorageBytes = if ($logicalDisks) {
    ($logicalDisks | Measure-Object -Property Size -Sum).Sum
} else {
    0
}

$systemProduct = if ($computerSystemProduct -is [System.Array]) { $computerSystemProduct | Select-Object -First 1 } else { $computerSystemProduct }
$systemUuid = if ($systemProduct -and $systemProduct.PSObject.Properties['UUID'] -and $systemProduct.UUID) { Get-SafeValue $systemProduct.UUID } else { $null }
$systemSku = if ($computer -and $computer.PSObject.Properties['SystemSKUNumber'] -and -not [string]::IsNullOrWhiteSpace($computer.SystemSKUNumber)) { $computer.SystemSKUNumber } else { $null }
$systemFamily = if ($computer -and $computer.PSObject.Properties['SystemFamily'] -and -not [string]::IsNullOrWhiteSpace($computer.SystemFamily)) { $computer.SystemFamily } else { $null }
$pcSystemType = if ($computer -and $computer.PSObject.Properties['PCSystemType']) { Get-PCSystemTypeName $computer.PCSystemType } else { $null }
$hypervisorFlag = if ($computer -and $computer.PSObject.Properties['HypervisorPresent']) { Format-Boolean $computer.HypervisorPresent } else { $null }

$gpuNames = @()
foreach ($gpu in $gpus) {
    $gpuName = Get-SafeValue $gpu.Name
    if (-not [string]::IsNullOrWhiteSpace($gpuName) -and -not $gpuNames.Contains($gpuName)) {
        $gpuNames += $gpuName
    }
}

$networkAdapterMap = @{}
foreach ($adapterInfo in @($networkAdaptersAll)) {
    if ($null -ne $adapterInfo.Index -and -not $networkAdapterMap.ContainsKey($adapterInfo.Index)) {
        $networkAdapterMap[$adapterInfo.Index] = $adapterInfo
    }
}

$ramModuleDescriptions = foreach ($module in $ramModules) {
    $slot = if ($module.DeviceLocator) { $module.DeviceLocator } else { 'Unknown slot' }
    $capacity = Format-Bytes $module.Capacity
    $speed = if ($module.Speed) { "{0} MHz" -f $module.Speed } else { 'Unknown speed' }
    $memoryType = Resolve-MemoryTypeName $module
    $manufacturer = if ($module.Manufacturer) { $module.Manufacturer } else { $null }
    $serialValue = Get-SanitizedSerial $module.SerialNumber
    $serial = if ($serialValue) { "SN: $serialValue" } else { $null }
    $parts = @($slot, $capacity, $speed)
    if ($memoryType) { $parts += $memoryType }
    if ($manufacturer) { $parts += $manufacturer }
    if ($serial) { $parts += $serial }
    ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
}

$physicalDiskDescriptions = foreach ($disk in $diskDrives) {
    $model = Get-SafeValue $disk.Model 'Unknown disk'
    $size = Format-Bytes $disk.Size
    $mediaType = if ($disk.PSObject.Properties['MediaType'] -and $disk.MediaType) { $disk.MediaType } elseif ($disk.InterfaceType) { $disk.InterfaceType } else { 'Unknown media' }
    $serialValue = if ($disk.PSObject.Properties['SerialNumber']) { Get-SanitizedSerial $disk.SerialNumber } else { $null }
    $serial = if ($serialValue) { "SN: $serialValue" } else { $null }
    $rotation = $null
    if ($disk.PSObject.Properties['RotationRate']) {
        $rotationValue = $disk.RotationRate
        if ($rotationValue -and $rotationValue -gt 0) { $rotation = "$rotationValue RPM" }
    }
    $parts = @($model, $size, $mediaType)
    if ($rotation) { $parts += $rotation }
    if ($serial) { $parts += $serial }
    ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
}

$logicalDiskDescriptions = foreach ($disk in $logicalDisks | Sort-Object -Property DeviceID) {
    $device = Get-SafeValue $disk.DeviceID
    $label = if ($disk.VolumeName) { $disk.VolumeName } else { $null }
    $filesystem = if ($disk.FileSystem) { $disk.FileSystem } else { 'Unknown FS' }
    $size = Format-Bytes $disk.Size
    $free = Format-Bytes $disk.FreeSpace
    $percentFree = Format-Percent $disk.FreeSpace $disk.Size
    $parts = @("$device", $label, "$filesystem", "Total: $size", "Free: $free ($percentFree free)")
    ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
}

$gpuDescriptions = foreach ($gpu in $gpus) {
    $name = Get-SafeValue $gpu.Name 'Unknown GPU'
    $driver = if ($gpu.DriverVersion) { "Driver $($gpu.DriverVersion)" } else { $null }
    $memory = if ($gpu.AdapterRAM) { "VRAM: $(Format-Bytes $gpu.AdapterRAM)" } else { $null }
    $parts = @($name, $memory, $driver)
    ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
}

$networkDescriptions = foreach ($adapter in $networkAdapters) {
    $description = Get-SafeValue $adapter.Description 'Unknown adapter'
    $mac = if ($adapter.MACAddress) { "MAC: $($adapter.MACAddress)" } else { $null }
    $detailedInfo = $null
    if ($adapter.PSObject.Properties['Index'] -and $null -ne $adapter.Index -and $networkAdapterMap.ContainsKey($adapter.Index)) {
        $detailedInfo = $networkAdapterMap[$adapter.Index]
    }
    $ips = @()
    if ($adapter.IPAddress) {
        foreach ($ip in $adapter.IPAddress) {
            if ($ip) { $ips += $ip }
        }
    }
    $gateways = @()
    if ($adapter.DefaultIPGateway) {
        foreach ($gw in $adapter.DefaultIPGateway) {
            if ($gw) { $gateways += $gw }
        }
    }
    $dnsServers = @()
    if ($adapter.DNSServerSearchOrder) {
        foreach ($dns in $adapter.DNSServerSearchOrder) {
            if ($dns) { $dnsServers += $dns }
        }
    }
    $adapterType = if ($detailedInfo -and $detailedInfo.PSObject.Properties['AdapterType'] -and $detailedInfo.AdapterType) { $detailedInfo.AdapterType } else { $null }
    $speed = if ($detailedInfo -and $detailedInfo.PSObject.Properties['Speed'] -and $detailedInfo.Speed -and $detailedInfo.Speed -gt 0) { Format-BitsPerSecond $detailedInfo.Speed } else { $null }
    $statusText = if ($detailedInfo -and $detailedInfo.PSObject.Properties['NetConnectionStatus']) { Get-NetworkStatusName $detailedInfo.NetConnectionStatus } else { $null }
    $dhcpStatus = if ($adapter.PSObject.Properties['DHCPEnabled']) { "DHCP: $(Format-Boolean $adapter.DHCPEnabled 'On' 'Off')" } else { $null }
    $parts = @($description)
    if ($adapterType) { $parts += $adapterType }
    if ($mac) { $parts += $mac }
    if ($ips.Count -gt 0) { $parts += "IP: $($ips -join ', ')" }
    if ($gateways.Count -gt 0) { $parts += "Gateway: $($gateways -join ', ')" }
    if ($dnsServers.Count -gt 0) { $parts += "DNS: $($dnsServers -join ', ')" }
    if ($speed) { $parts += "Speed: $speed" }
    if ($statusText) { $parts += "Status: $statusText" }
    if ($dhcpStatus) { $parts += $dhcpStatus }
    ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
}

$monitorIdentityMap = @{}
foreach ($entry in @($monitorIdentitiesRaw)) {
    if (-not $entry) { continue }
    $monitorIdentityMap[$entry.InstanceName] = [pscustomobject]@{
        InstanceName   = $entry.InstanceName
        Manufacturer   = ConvertFrom-WmiCharArray $entry.ManufacturerName
        Serial         = ConvertFrom-WmiCharArray $entry.SerialNumberID
        ProductCode    = ConvertFrom-WmiCharArray $entry.ProductCodeID
        FriendlyName   = ConvertFrom-WmiCharArray $entry.UserFriendlyName
        Year           = if ($entry.PSObject.Properties['YearOfManufacture'] -and $entry.YearOfManufacture -gt 0) { $entry.YearOfManufacture } else { $null }
        Week           = if ($entry.PSObject.Properties['WeekOfManufacture'] -and $entry.WeekOfManufacture -gt 0) { $entry.WeekOfManufacture } else { $null }
    }
}

$monitorParamsMap = @{}
foreach ($param in @($monitorParamsRaw)) {
    if (-not $param) { continue }
    $monitorParamsMap[$param.InstanceName] = $param
}

$monitorDescriptions = @()
$desktopMonitorList = @($desktopMonitors)
foreach ($monitor in $desktopMonitorList) {
    $identityEntry = $null
    $pnpId = $null
    if ($monitor.PSObject.Properties['PNPDeviceID'] -and $monitor.PNPDeviceID) {
        $pnpId = $monitor.PNPDeviceID
        $pattern = "$pnpId*"
        $identityEntry = $monitorIdentityMap.GetEnumerator() | Where-Object { $_.Key -like $pattern } | Select-Object -First 1
    }
    $identity = if ($identityEntry) { $identityEntry.Value } else { $null }
    $param = $null
    if ($identityEntry -and $monitorParamsMap.ContainsKey($identityEntry.Key)) {
        $param = $monitorParamsMap[$identityEntry.Key]
    } elseif ($pnpId) {
        $paramPattern = "$pnpId*"
        $paramEntry = $monitorParamsMap.GetEnumerator() | Where-Object { $_.Key -like $paramPattern } | Select-Object -First 1
        if ($paramEntry) { $param = $paramEntry.Value }
    }
    $displayName = if ($identity -and $identity.FriendlyName) { $identity.FriendlyName } elseif ($monitor.PSObject.Properties['Name'] -and $monitor.Name) { $monitor.Name } elseif ($monitor.PSObject.Properties['Caption'] -and $monitor.Caption) { $monitor.Caption } else { 'Display' }
    $manufacturer = if ($identity -and $identity.Manufacturer) { $identity.Manufacturer } elseif ($monitor.PSObject.Properties['MonitorManufacturer'] -and $monitor.MonitorManufacturer) { $monitor.MonitorManufacturer } else { $null }
    $serial = if ($identity -and $identity.Serial) { $identity.Serial } elseif ($monitor.PSObject.Properties['SerialNumber'] -and $monitor.SerialNumber) { $monitor.SerialNumber } else { $null }
    $resolution = $null
    if ($monitor.PSObject.Properties['ScreenWidth'] -and $monitor.ScreenWidth -gt 0 -and $monitor.PSObject.Properties['ScreenHeight'] -and $monitor.ScreenHeight -gt 0) {
        $resolution = "{0}x{1}" -f $monitor.ScreenWidth, $monitor.ScreenHeight
    } elseif ($param -and $param.PSObject.Properties['MaxHorizontalActive'] -and $param.MaxHorizontalActive -gt 0 -and $param.MaxVerticalActive -gt 0) {
        $resolution = "{0}x{1}" -f $param.MaxHorizontalActive, $param.MaxVerticalActive
    }
    $refresh = if ($param -and $param.PSObject.Properties['MaxRefreshRate'] -and $param.MaxRefreshRate -gt 0) { "{0} Hz" -f $param.MaxRefreshRate } else { $null }
    $sizeInches = $null
    if ($param -and $param.PSObject.Properties['MaxHorizontalImageSize'] -and $param.MaxHorizontalImageSize -gt 0 -and $param.MaxVerticalImageSize -gt 0) {
        $diagCm = [math]::Sqrt([math]::Pow($param.MaxHorizontalImageSize, 2) + [math]::Pow($param.MaxVerticalImageSize, 2))
        if ($diagCm -gt 0) { $sizeInches = ("{0:N1}" -f ($diagCm / 2.54)) + '"' }
    }
    $year = if ($identity -and $identity.Year) { $identity.Year } else { $null }
    $parts = @($displayName)
    if ($resolution) { $parts += "Resolution: $resolution" }
    if ($refresh) { $parts += "Refresh: $refresh" }
    if ($sizeInches) { $parts += "Size: $sizeInches" }
    if ($manufacturer) { $parts += $manufacturer }
    if ($serial) { $parts += "Serial: $serial" }
    if ($year) { $parts += "Year: $year" }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $monitorDescriptions += $description }
}

if (-not $monitorDescriptions -and $monitorIdentityMap.Count -gt 0) {
    foreach ($entry in $monitorIdentityMap.GetEnumerator()) {
        $identity = $entry.Value
        $parts = @($identity.FriendlyName, $identity.Manufacturer)
        if ($identity.Serial) { $parts += "Serial: $($identity.Serial)" }
        if ($identity.Year) { $parts += "Year: $($identity.Year)" }
        $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
        if (-not [string]::IsNullOrWhiteSpace($description)) { $monitorDescriptions += $description }
    }
}

$audioDescriptions = @()
foreach ($device in @($soundDevices)) {
    if (-not $device) { continue }
    $name = if ($device.PSObject.Properties['Name'] -and $device.Name) { $device.Name } else { 'Audio Device' }
    $manufacturer = if ($device.PSObject.Properties['Manufacturer'] -and $device.Manufacturer) { $device.Manufacturer } else { $null }
    $product = if ($device.PSObject.Properties['ProductName'] -and $device.ProductName) { $device.ProductName } else { $null }
    $status = if ($device.PSObject.Properties['Status'] -and $device.Status) { "Status: $($device.Status)" } else { $null }
    $driver = if ($device.PSObject.Properties['DriverVersion'] -and $device.DriverVersion) { "Driver $($device.DriverVersion)" } else { $null }
    $parts = @($name)
    if ($product -and $product -ne $name) { $parts += $product }
    if ($manufacturer -and $manufacturer -ne $name) { $parts += $manufacturer }
    if ($driver) { $parts += $driver }
    if ($status) { $parts += $status }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $audioDescriptions += $description }
}

$batteryDescriptions = @()
$batterySummary = $null
$primaryBattery = $null
foreach ($battery in @($batteries)) {
    if (-not $battery) { continue }
    if (-not $primaryBattery) { $primaryBattery = $battery }
    $name = if ($battery.PSObject.Properties['Name'] -and $battery.Name) { $battery.Name } elseif ($battery.PSObject.Properties['DeviceID'] -and $battery.DeviceID) { $battery.DeviceID } else { 'Battery' }
    $chargeValue = if ($battery.PSObject.Properties['EstimatedChargeRemaining']) { $battery.PSObject.Properties['EstimatedChargeRemaining'].Value } else { $null }
    $charge = if ($chargeValue -ne $null -and $chargeValue -ge 0) { "Charge: {0}%" -f $chargeValue } else { $null }
    $status = if ($battery.PSObject.Properties['BatteryStatus']) { Get-BatteryStatusName $battery.BatteryStatus } else { $null }
    $chemistry = if ($battery.PSObject.Properties['Chemistry']) { Get-BatteryChemistryName $battery.Chemistry } else { $null }
    $voltage = if ($battery.PSObject.Properties['DesignVoltage']) { Format-Voltage $battery.DesignVoltage } else { $null }
    $runtime = $null
    if ($battery.PSObject.Properties['EstimatedRunTime'] -and $battery.EstimatedRunTime -and $battery.EstimatedRunTime -lt [int]::MaxValue) {
        $runtimeSpan = [TimeSpan]::FromMinutes([double]$battery.EstimatedRunTime)
        $runtime = "Runtime: $(Format-TimeSpan $runtimeSpan)"
    }
    $parts = @($name)
    if ($chemistry) { $parts += $chemistry }
    if ($charge) { $parts += $charge }
    if ($status) { $parts += "Status: $status" }
    if ($voltage) { $parts += "Voltage: $voltage" }
    if ($runtime) { $parts += $runtime }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $batteryDescriptions += $description }
}

if ($primaryBattery) {
    $summaryParts = @()
    $primaryCharge = if ($primaryBattery.PSObject.Properties['EstimatedChargeRemaining']) { $primaryBattery.PSObject.Properties['EstimatedChargeRemaining'].Value } else { $null }
    if ($primaryCharge -ne $null -and $primaryCharge -ge 0) {
        $summaryParts += ("{0}%" -f $primaryCharge)
    }
    if ($primaryBattery.PSObject.Properties['BatteryStatus']) {
        $statusLabel = Get-BatteryStatusName $primaryBattery.BatteryStatus
        if ($statusLabel) { $summaryParts += $statusLabel }
    }
    if ($summaryParts) { $batterySummary = $summaryParts -join ' ' }
}

$keyboardDescriptions = @()
foreach ($keyboard in @($keyboards)) {
    if (-not $keyboard) { continue }
    $name = if ($keyboard.PSObject.Properties['Name'] -and $keyboard.Name) { $keyboard.Name } elseif ($keyboard.PSObject.Properties['Description'] -and $keyboard.Description) { $keyboard.Description } else { 'Keyboard' }
    $layout = if ($keyboard.PSObject.Properties['Layout'] -and $keyboard.Layout) { "Layout: $($keyboard.Layout)" } else { $null }
    $interface = if ($keyboard.PSObject.Properties['InterfaceType'] -and $keyboard.InterfaceType) { $keyboard.InterfaceType } else { $null }
    $deviceId = if ($keyboard.PSObject.Properties['DeviceID'] -and $keyboard.DeviceID) { $keyboard.DeviceID } else { $null }
    $parts = @($name)
    if ($interface) { $parts += $interface }
    if ($layout) { $parts += $layout }
    if ($deviceId) { $parts += $deviceId }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $keyboardDescriptions += $description }
}

$pointingDescriptions = @()
foreach ($pointer in @($pointingDevices)) {
    if (-not $pointer) { continue }
    $name = if ($pointer.PSObject.Properties['Name'] -and $pointer.Name) { $pointer.Name } elseif ($pointer.PSObject.Properties['Description'] -and $pointer.Description) { $pointer.Description } else { 'Pointing Device' }
    $manufacturer = if ($pointer.PSObject.Properties['Manufacturer'] -and $pointer.Manufacturer) { $pointer.Manufacturer } else { $null }
    $hardwareType = if ($pointer.PSObject.Properties['HardwareType'] -and $pointer.HardwareType) { $pointer.HardwareType } else { $null }
    $interface = if ($pointer.PSObject.Properties['Interface'] -and $pointer.Interface) { $pointer.Interface } elseif ($pointer.PSObject.Properties['DeviceInterface'] -and $pointer.DeviceInterface) { $pointer.DeviceInterface } else { $null }
    $parts = @($name)
    if ($manufacturer) { $parts += $manufacturer }
    if ($hardwareType) { $parts += $hardwareType }
    if ($interface) { $parts += "Interface: $interface" }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $pointingDescriptions += $description }
}

$printerDescriptions = @()
foreach ($printer in @($printers)) {
    if (-not $printer) { continue }
    $name = if ($printer.PSObject.Properties['Name'] -and $printer.Name) { $printer.Name } else { 'Printer' }
    $port = if ($printer.PSObject.Properties['PortName'] -and $printer.PortName) { "Port: $($printer.PortName)" } else { $null }
    $driver = if ($printer.PSObject.Properties['DriverName'] -and $printer.DriverName) { "Driver: $($printer.DriverName)" } else { $null }
    $default = if ($printer.PSObject.Properties['Default'] -and $printer.Default) { 'Default' } else { $null }
    $status = if ($printer.PSObject.Properties['PrinterStatus'] -and $printer.PrinterStatus) { "Status: $($printer.PrinterStatus)" } else { $null }
    $parts = @($name)
    if ($default) { $parts += $default }
    if ($port) { $parts += $port }
    if ($driver) { $parts += $driver }
    if ($status) { $parts += $status }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $printerDescriptions += $description }
}

$usbControllerDescriptions = @()
foreach ($controller in @($usbControllers)) {
    if (-not $controller) { continue }
    $name = if ($controller.PSObject.Properties['Name'] -and $controller.Name) { $controller.Name } else { 'USB Controller' }
    $manufacturer = if ($controller.PSObject.Properties['Manufacturer'] -and $controller.Manufacturer) { $controller.Manufacturer } else { $null }
    $status = if ($controller.PSObject.Properties['Status'] -and $controller.Status) { "Status: $($controller.Status)" } else { $null }
    $parts = @($name)
    if ($manufacturer) { $parts += $manufacturer }
    if ($status) { $parts += $status }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $usbControllerDescriptions += $description }
}

$usbHubDescriptions = @()
foreach ($hub in @($usbHubs)) {
    if (-not $hub) { continue }
    $name = if ($hub.PSObject.Properties['Name'] -and $hub.Name) { $hub.Name } else { 'USB Hub' }
    $status = if ($hub.PSObject.Properties['Status'] -and $hub.Status) { "Status: $($hub.Status)" } else { $null }
    $deviceId = if ($hub.PSObject.Properties['DeviceID'] -and $hub.DeviceID) { $hub.DeviceID } else { $null }
    $parts = @($name)
    if ($status) { $parts += $status }
    if ($deviceId) { $parts += $deviceId }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $usbHubDescriptions += $description }
}

$cdromDescriptions = @()
foreach ($drive in @($cdromDrives)) {
    if (-not $drive) { continue }
    $name = if ($drive.PSObject.Properties['Name'] -and $drive.Name) { $drive.Name } else { 'Optical Drive' }
    $driveLetter = if ($drive.PSObject.Properties['Drive'] -and $drive.Drive) { $drive.Drive } else { $null }
    $mediaType = if ($drive.PSObject.Properties['MediaType'] -and $drive.MediaType) { $drive.MediaType } else { $null }
    $status = if ($drive.PSObject.Properties['Status'] -and $drive.Status) { "Status: $($drive.Status)" } else { $null }
    $parts = @($name)
    if ($driveLetter) { $parts += $driveLetter }
    if ($mediaType) { $parts += $mediaType }
    if ($status) { $parts += $status }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $cdromDescriptions += $description }
}

$partitionDriveLettersMap = @{}
foreach ($link in @($logicalToPartitions)) {
    if (-not $link) { continue }
    $partitionDeviceId = Get-CimPathValue $link.Antecedent 'DeviceID'
    $logicalDeviceId = Get-CimPathValue $link.Dependent 'DeviceID'
    if (-not $partitionDeviceId -or -not $logicalDeviceId) { continue }
    if (-not $partitionDriveLettersMap.ContainsKey($partitionDeviceId)) { $partitionDriveLettersMap[$partitionDeviceId] = @() }
    if (-not ($partitionDriveLettersMap[$partitionDeviceId] -contains $logicalDeviceId)) {
        $partitionDriveLettersMap[$partitionDeviceId] += $logicalDeviceId
    }
}

$partitionDescriptions = foreach ($partition in @($diskPartitions | Sort-Object -Property DiskIndex, Index)) {
    if (-not $partition) { continue }
    $name = if ($partition.PSObject.Properties['Name'] -and $partition.Name) { $partition.Name } else { Get-SafeValue $partition.DeviceID }
    $size = if ($partition.PSObject.Properties['Size']) { Format-Bytes $partition.Size } else { $null }
    $type = if ($partition.PSObject.Properties['Type'] -and $partition.Type) { $partition.Type } else { $null }
    $diskIndex = if ($partition.PSObject.Properties['DiskIndex']) { $partition.DiskIndex } else { $null }
    $index = if ($partition.PSObject.Properties['Index']) { $partition.Index } else { $null }
    if ($diskIndex -ne $null -and $index -ne $null) { $name = "Disk $diskIndex Partition $index" }
    $drives = $null
    if ($partition.PSObject.Properties['DeviceID'] -and $partition.DeviceID -and $partitionDriveLettersMap.ContainsKey($partition.DeviceID)) {
        $drives = $partitionDriveLettersMap[$partition.DeviceID] -join ', '
    }
    $boot = if ($partition.PSObject.Properties['BootPartition'] -and $partition.BootPartition) { 'Boot' } elseif ($partition.PSObject.Properties['Bootable'] -and $partition.Bootable) { 'Bootable' } else { $null }
    $primary = if ($partition.PSObject.Properties['PrimaryPartition'] -and $partition.PrimaryPartition) { 'Primary' } else { $null }
    $parts = @($name)
    if ($type) { $parts += $type }
    if ($size) { $parts += "Size: $size" }
    if ($drives) { $parts += "Drives: $drives" }
    if ($boot) { $parts += $boot }
    if ($primary) { $parts += $primary }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $description }
}

$pageFileDescriptions = foreach ($pageFile in @($pageFiles)) {
    if (-not $pageFile) { continue }
    $name = if ($pageFile.PSObject.Properties['Name'] -and $pageFile.Name) { $pageFile.Name } else { 'Page File' }
    $allocated = if ($pageFile.PSObject.Properties['AllocatedBaseSize'] -and $pageFile.AllocatedBaseSize -gt 0) { Format-Bytes ($pageFile.AllocatedBaseSize * 1MB) } else { $null }
    $current = if ($pageFile.PSObject.Properties['CurrentUsage'] -and $pageFile.CurrentUsage -gt 0) { Format-Bytes ($pageFile.CurrentUsage * 1MB) } else { $null }
    $peak = if ($pageFile.PSObject.Properties['PeakUsage'] -and $pageFile.PeakUsage -gt 0) { Format-Bytes ($pageFile.PeakUsage * 1MB) } else { $null }
    $parts = @($name)
    if ($allocated) { $parts += "Allocated: $allocated" }
    if ($current) { $parts += "In Use: $current" }
    if ($peak) { $parts += "Peak: $peak" }
    $description = ($parts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | '
    if (-not [string]::IsNullOrWhiteSpace($description)) { $description }
}

$chassisNames = @()
foreach ($enclosure in @($systemEnclosures)) {
    if (-not $enclosure) { continue }
    if ($enclosure.PSObject.Properties['ChassisTypes'] -and $enclosure.ChassisTypes) {
        foreach ($code in $enclosure.ChassisTypes) {
            $name = Get-ChassisTypeName $code
            if ($name) { $chassisNames += $name }
        }
    }
}
$chassisNames = @($chassisNames | Sort-Object -Unique)

$primaryEnclosure = @($systemEnclosures) | Select-Object -First 1
$enclosureDetails = $null
$enclosureAssetTag = $null
if ($primaryEnclosure) {
    $detailParts = @()
    if ($primaryEnclosure.PSObject.Properties['SMBIOSAssetTag'] -and $primaryEnclosure.SMBIOSAssetTag) {
        $enclosureAssetTag = $primaryEnclosure.SMBIOSAssetTag
        $detailParts += "Asset Tag: $($primaryEnclosure.SMBIOSAssetTag)"
    }
    if ($primaryEnclosure.PSObject.Properties['PowerSupplyState'] -and $primaryEnclosure.PowerSupplyState) {
        $stateName = Get-EnclosureStateName $primaryEnclosure.PowerSupplyState
        if ($stateName) { $detailParts += "Power Supply: $stateName" }
    }
    if ($primaryEnclosure.PSObject.Properties['ThermalState'] -and $primaryEnclosure.ThermalState) {
        $thermalName = Get-EnclosureStateName $primaryEnclosure.ThermalState
        if ($thermalName) { $detailParts += "Thermal: $thermalName" }
    }
    if ($primaryEnclosure.PSObject.Properties['SecurityStatus'] -and $primaryEnclosure.SecurityStatus) {
        $securityName = Get-EnclosureSecurityStatusName $primaryEnclosure.SecurityStatus
        if ($securityName) { $detailParts += "Security: $securityName" }
    }
    if ($primaryEnclosure.PSObject.Properties['BatteryStatus'] -and $primaryEnclosure.BatteryStatus) {
        $batteryState = Get-EnclosureBatteryStatusName $primaryEnclosure.BatteryStatus
        if ($batteryState) { $detailParts += "Enclosure Battery: $batteryState" }
    }
    if ($detailParts) { $enclosureDetails = ($detailParts | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ' | ' }
}

$monitorCount = @($monitorDescriptions).Count
$audioPrimary = if (@($soundDevices).Count -gt 0 -and $soundDevices[0].PSObject.Properties['Name']) { $soundDevices[0].Name } else { $null }
$memoryFormFactors = @()
foreach ($module in $ramModules) {
    $formFactorName = Get-MemoryFormFactorName $module.FormFactor
    if ($formFactorName) { $memoryFormFactors += $formFactorName }
}

$memoryTypes = @()
foreach ($module in $ramModules) {
    $memoryTypeName = Resolve-MemoryTypeName $module
    if ($memoryTypeName) { $memoryTypes += $memoryTypeName }
}

$installDate = if ($os) { Convert-FromDmtfDate $os.InstallDate } else { $null }
$lastBoot = if ($os) { Convert-FromDmtfDate $os.LastBootUpTime } else { $null }
$uptime = if ($lastBoot) { $now - $lastBoot } else { $null }

$summaryItems = @(
    [pscustomobject]@{ Label = 'Processor'; Value = $cpuName; TargetId = 'section-processor' },
    [pscustomobject]@{ Label = 'Graphics'; Value = if ($gpuNames.Count -gt 0) { $gpuNames -join ', ' } else { 'N/A' }; TargetId = 'section-graphics' },
    [pscustomobject]@{ Label = 'Memory'; Value = if ($totalRamBytes -gt 0) { "$(Format-Bytes $totalRamBytes) across $(@($ramModules).Count) module(s)" } else { 'N/A' }; TargetId = 'section-memory' },
    [pscustomobject]@{ Label = 'Storage'; Value = if ($totalStorageBytes -gt 0) { "$(Format-Bytes $totalStorageBytes) across $(@($logicalDisks).Count) volume(s)" } else { 'N/A' }; TargetId = 'section-storage' },
    [pscustomobject]@{ Label = 'Motherboard'; Value = if ($baseboard) { Get-SafeValue ($baseboard.Manufacturer + ' ' + $baseboard.Product) 'N/A' } else { 'N/A' }; TargetId = 'section-motherboard-bios' },
    [pscustomobject]@{ Label = 'Operating System'; Value = if ($os) { "$(Get-SafeValue $os.Caption) ($(Get-SafeValue $os.OSArchitecture))" } else { 'N/A' }; TargetId = 'section-operating-system' },
    [pscustomobject]@{ Label = 'Displays'; Value = if ($monitorCount -gt 0) { "$monitorCount connected" } else { 'N/A' }; TargetId = 'section-displays' },
    [pscustomobject]@{ Label = 'Audio'; Value = if ($audioPrimary) { $audioPrimary } elseif ($audioDescriptions) { $audioDescriptions[0] } else { 'N/A' }; TargetId = 'section-audio' },
    [pscustomobject]@{ Label = 'Battery'; Value = if ($batteryDescriptions) { if ($batterySummary) { $batterySummary } else { "$(@($batteries).Count) battery(s)" } } else { 'No battery' }; TargetId = 'section-power-chassis' },
    [pscustomobject]@{ Label = 'Chassis'; Value = if (@($chassisNames).Count -gt 0) { ($chassisNames | Sort-Object -Unique) -join ', ' } else { 'N/A' }; TargetId = 'section-power-chassis' }
)

$sections = @()

$systemRows = @()
$systemRows += [ordered]@{ Label = 'Manufacturer'; Value = $computerMfg }
$systemRows += [ordered]@{ Label = 'Model'; Value = $computerModel }
$systemRows += [ordered]@{ Label = 'System Type'; Value = if ($computer) { Get-SafeValue $computer.SystemType } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'Platform Role'; Value = if ($pcSystemType) { $pcSystemType } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'System SKU'; Value = if ($systemSku) { $systemSku } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'System Family'; Value = if ($systemFamily) { $systemFamily } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'Domain / Workgroup'; Value = if ($computer) { Get-SafeValue $computer.Domain } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'Hypervisor Present'; Value = if ($hypervisorFlag) { $hypervisorFlag } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'Chassis Type'; Value = if (@($chassisNames).Count -gt 0) { ($chassisNames | Sort-Object -Unique) -join ', ' } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'Asset Tag'; Value = if ($enclosureAssetTag) { $enclosureAssetTag } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'System UUID'; Value = if ($systemUuid) { $systemUuid } else { 'N/A' } }
$systemRows += [ordered]@{ Label = 'Total Physical Memory'; Value = if ($totalRamBytes -gt 0) { Format-Bytes $totalRamBytes } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-system-overview'; Title = 'System Overview'; Rows = $systemRows }

$osRows = @()
$osRows += [ordered]@{ Label = 'Name'; Value = if ($os) { Get-SafeValue $os.Caption } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Version'; Value = if ($os) { Get-SafeValue $os.Version } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Build'; Value = if ($os) { Get-SafeValue $os.BuildNumber } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Architecture'; Value = if ($os) { Get-SafeValue $os.OSArchitecture } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Serial Number'; Value = if ($os) { Get-SafeValue $os.SerialNumber } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'System Directory'; Value = if ($os) { Get-SafeValue $os.SystemDirectory } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Windows Directory'; Value = if ($os) { Get-SafeValue $os.WindowsDirectory } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Registered User'; Value = if ($os) { Get-SafeValue $os.RegisteredUser } else { 'N/A' } }
$osRows += [ordered]@{ Label = 'Install Date'; Value = Format-DateTime $installDate }
$osRows += [ordered]@{ Label = 'Last Boot'; Value = Format-DateTime $lastBoot }
$osRows += [ordered]@{ Label = 'Uptime'; Value = if ($uptime) { Format-TimeSpan $uptime } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-operating-system'; Title = 'Operating System'; Rows = $osRows }

$cpuRows = @()
$cpuRows += [ordered]@{ Label = 'Name'; Value = $cpuName }
$cpuRows += [ordered]@{ Label = 'Manufacturer'; Value = if ($primaryCpu) { Get-SafeValue $primaryCpu.Manufacturer } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Description'; Value = if ($primaryCpu) { Get-SafeValue $primaryCpu.Description } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Socket'; Value = if ($primaryCpu -and $primaryCpu.PSObject.Properties['SocketDesignation']) { Get-SafeValue $primaryCpu.SocketDesignation } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Cores'; Value = if ($primaryCpu) { Get-SafeValue $primaryCpu.NumberOfCores } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Logical Processors'; Value = if ($primaryCpu) { Get-SafeValue $primaryCpu.NumberOfLogicalProcessors } else { 'N/A' } }
$cpuAddressWidth = if ($primaryCpu -and $primaryCpu.PSObject.Properties['AddressWidth']) { $primaryCpu.AddressWidth } else { $null }
$cpuRows += [ordered]@{ Label = 'Address Width'; Value = if ($cpuAddressWidth) { "{0}-bit" -f $cpuAddressWidth } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Current Clock'; Value = if ($primaryCpu) { Format-ClockSpeed $primaryCpu.CurrentClockSpeed } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Max Clock'; Value = if ($primaryCpu) { Format-ClockSpeed $primaryCpu.MaxClockSpeed } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Virtualization Firmware Enabled'; Value = if ($primaryCpu) { Format-Boolean $primaryCpu.VirtualizationFirmwareEnabled } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Processor ID'; Value = if ($primaryCpu -and $primaryCpu.PSObject.Properties['ProcessorId']) { Get-SafeValue $primaryCpu.ProcessorId } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Second Level Cache'; Value = if ($primaryCpu -and $primaryCpu.L2CacheSize) { Format-Bytes ($primaryCpu.L2CacheSize * 1024) } else { 'N/A' } }
$cpuRows += [ordered]@{ Label = 'Third Level Cache'; Value = if ($primaryCpu -and $primaryCpu.L3CacheSize) { Format-Bytes ($primaryCpu.L3CacheSize * 1024) } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-processor'; Title = 'Processor'; Rows = $cpuRows }

$memoryRows = @()
$memoryRows += [ordered]@{ Label = 'Installed Memory'; Value = if ($totalRamBytes -gt 0) { Format-Bytes $totalRamBytes } else { 'N/A' } }
$memoryRows += [ordered]@{ Label = 'Modules Detected'; Value = @($ramModules).Count }
$memoryRows += [ordered]@{ Label = 'Configured Clock'; Value = if ($ramModules -and ($ramModules.Speed | Where-Object { $_ })) { "$([math]::Round(($ramModules | Where-Object { $_.Speed } | Measure-Object -Property Speed -Average).Average)) MHz (avg)" } else { 'N/A' } }
$memoryRows += [ordered]@{ Label = 'Form Factor'; Value = if ($memoryFormFactors) { ($memoryFormFactors | Sort-Object -Unique) -join ', ' } else { 'N/A' } }
$memoryRows += [ordered]@{ Label = 'Memory Type'; Value = if ($memoryTypes) { ($memoryTypes | Sort-Object -Unique) -join ', ' } else { 'N/A' } }
$memoryRows += [ordered]@{ Label = 'Modules'; Value = if ($ramModuleDescriptions) { $ramModuleDescriptions } else { 'N/A' } }
$memoryRows += [ordered]@{ Label = 'Page Files'; Value = if ($pageFileDescriptions) { $pageFileDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-memory'; Title = 'Memory'; Rows = $memoryRows }

$storageRows = @()
$storageRows += [ordered]@{ Label = 'Total Storage'; Value = if ($totalStorageBytes -gt 0) { Format-Bytes $totalStorageBytes } else { 'N/A' } }
$storageRows += [ordered]@{ Label = 'Physical Disks'; Value = if ($physicalDiskDescriptions) { $physicalDiskDescriptions } else { 'N/A' } }
$storageRows += [ordered]@{ Label = 'Logical Volumes'; Value = if ($logicalDiskDescriptions) { $logicalDiskDescriptions } else { 'N/A' } }
$storageRows += [ordered]@{ Label = 'Partitions'; Value = if ($partitionDescriptions) { $partitionDescriptions } else { 'N/A' } }
$storageRows += [ordered]@{ Label = 'Optical Drives'; Value = if ($cdromDescriptions) { $cdromDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-storage'; Title = 'Storage'; Rows = $storageRows }

$motherboardRows = @()
$motherboardRows += [ordered]@{ Label = 'Manufacturer'; Value = if ($baseboard) { Get-SafeValue $baseboard.Manufacturer } else { 'N/A' } }
$motherboardRows += [ordered]@{ Label = 'Model'; Value = if ($baseboard) { Get-SafeValue $baseboard.Product } else { 'N/A' } }
$motherboardRows += [ordered]@{ Label = 'Serial Number'; Value = if ($baseboard) { Get-SafeValue ($baseboard.SerialNumber) } else { 'N/A' } }
$motherboardRows += [ordered]@{ Label = 'BIOS Version'; Value = if ($bios) { Get-SafeValue $bios.SMBIOSBIOSVersion } else { 'N/A' } }
$motherboardRows += [ordered]@{ Label = 'BIOS Manufacturer'; Value = if ($bios) { Get-SafeValue $bios.Manufacturer } else { 'N/A' } }
$motherboardRows += [ordered]@{ Label = 'SMBIOS Version'; Value = if ($bios -and $bios.PSObject.Properties['SMBIOSMajorVersion'] -and $bios.SMBIOSMajorVersion -ge 0) { "v$($bios.SMBIOSMajorVersion).$($bios.SMBIOSMinorVersion)" } else { 'N/A' } }
$motherboardRows += [ordered]@{ Label = 'BIOS Release Date'; Value = if ($bios) { Format-DateTime (Convert-FromDmtfDate $bios.ReleaseDate) } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-motherboard-bios'; Title = 'Motherboard & BIOS'; Rows = $motherboardRows }

$graphicsRows = @()
$graphicsRows += [ordered]@{ Label = 'Adapters'; Value = if ($gpuDescriptions) { $gpuDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-graphics'; Title = 'Graphics'; Rows = $graphicsRows }

$networkRows = @()
$networkRows += [ordered]@{ Label = 'Adapters'; Value = if ($networkDescriptions) { $networkDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-network'; Title = 'Network'; Rows = $networkRows }

$displayRows = @()
$displayRows += [ordered]@{ Label = 'Total Displays'; Value = if ($monitorCount -gt 0) { $monitorCount } else { 0 } }
$displayRows += [ordered]@{ Label = 'Connected Displays'; Value = if ($monitorDescriptions) { $monitorDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-displays'; Title = 'Displays'; Rows = $displayRows }

$audioRows = @()
$audioRows += [ordered]@{ Label = 'Audio Devices'; Value = if ($audioDescriptions) { $audioDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-audio'; Title = 'Audio'; Rows = $audioRows }

$powerRows = @()
$powerRows += [ordered]@{ Label = 'Battery Summary'; Value = if ($batteryDescriptions) { if ($batterySummary) { $batterySummary } else { "$(@($batteries).Count) battery(s)" } } else { 'No battery detected' } }
$powerRows += [ordered]@{ Label = 'Batteries'; Value = if ($batteryDescriptions) { $batteryDescriptions } else { 'N/A' } }
$powerRows += [ordered]@{ Label = 'Enclosure Health'; Value = if ($enclosureDetails) { $enclosureDetails } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-power-chassis'; Title = 'Power & Chassis'; Rows = $powerRows }

$peripheralRows = @()
$peripheralRows += [ordered]@{ Label = 'Keyboards'; Value = if ($keyboardDescriptions) { $keyboardDescriptions } else { 'N/A' } }
$peripheralRows += [ordered]@{ Label = 'Pointing Devices'; Value = if ($pointingDescriptions) { $pointingDescriptions } else { 'N/A' } }
$peripheralRows += [ordered]@{ Label = 'Printers'; Value = if ($printerDescriptions) { $printerDescriptions } else { 'N/A' } }
$peripheralRows += [ordered]@{ Label = 'USB Controllers'; Value = if ($usbControllerDescriptions) { $usbControllerDescriptions } else { 'N/A' } }
$peripheralRows += [ordered]@{ Label = 'USB Hubs'; Value = if ($usbHubDescriptions) { $usbHubDescriptions } else { 'N/A' } }
$sections += [pscustomobject]@{ Id = 'section-peripherals'; Title = 'Peripherals'; Rows = $peripheralRows }

$summaryCards = foreach ($card in $summaryItems) {
    $label = Encode-Html $card.Label
    $value = Encode-Html (Get-SafeValue $card.Value)
    $targetAttr = ''
    if ($card.PSObject.Properties['TargetId'] -and $card.TargetId) {
        $targetAttr = " data-target='$(Encode-Html $card.TargetId)'"
    }
    @"
<button class='summary-card' type='button'$targetAttr>
    <div class='summary-card-header'>
        <h3>$label</h3>
    </div>
    <p class='summary-card-value'>$value</p>
</button>
"@.Trim()
}

$sectionsHtml = foreach ($section in $sections) {
    $rowsHtml = foreach ($row in $section.Rows) {
        $valueHtml = ConvertTo-HtmlValue $row.Value
        "<tr><th>$(Encode-Html $row.Label)</th><td>$valueHtml</td></tr>"
    }
    $sectionIdAttr = ''
    if ($section.PSObject.Properties['Id'] -and $section.Id) {
        $sectionIdAttr = " id='$(Encode-Html $section.Id)'"
    }
    @"
<div class='section'$sectionIdAttr>
    <div class='section-header'>
        <h2>$(Encode-Html $section.Title)</h2>
        <div class='section-actions'>
            <button class='copy-button' type='button' aria-label='Copy section'>Copy</button>
            <span class='copy-feedback' aria-live='polite'></span>
        </div>
    </div>
    <table class='kv-table'>$(($rowsHtml -join ''))</table>
</div>
"@.Trim()
}

$html = @"
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>PC Hardware Report</title>
    <style>
        :root {
            color-scheme: dark;
            --bg-primary: #0b1120;
            --bg-panel: #111827;
            --bg-panel-glass: rgba(15, 23, 42, 0.85);
            --bg-card: rgba(30, 41, 59, 0.95);
            --bg-card-hover: rgba(51, 65, 85, 0.95);
            --border-soft: rgba(148, 163, 184, 0.2);
            --text-primary: #e2e8f0;
            --text-secondary: #94a3b8;
            --accent: linear-gradient(135deg, #6366f1 0%, #22d3ee 100%);
            --accent-soft: rgba(99, 102, 241, 0.28);
            --shadow-strong: 0 30px 60px rgba(15, 23, 42, 0.55);
            --shadow-soft: 0 14px 30px rgba(15, 23, 42, 0.45);
            --radius-lg: 20px;
            --radius-md: 14px;
            --radius-sm: 10px;
            --transition-fast: 180ms ease;
        }

        * {
            box-sizing: border-box;
        }

        body {
            margin: 0;
            padding: 32px;
            min-height: 100vh;
            font-family: 'Segoe UI', 'Inter', system-ui, sans-serif;
            background: radial-gradient(circle at top, #1e293b 0%, #0f172a 45%, #020617 100%);
            color: var(--text-primary);
            display: flex;
            justify-content: center;
            align-items: flex-start;
        }

        .container {
            width: 100%;
            max-width: 1280px;
            background: var(--bg-panel-glass);
            border: 1px solid var(--border-soft);
            border-radius: var(--radius-lg);
            overflow: hidden;
            box-shadow: var(--shadow-strong);
            backdrop-filter: blur(24px);
        }

        .header {
            padding: 40px 48px 36px;
            position: relative;
            overflow: hidden;
        }

        .header::before {
            content: '';
            position: absolute;
            inset: 0;
            background: var(--accent);
            opacity: 0.18;
        }

        .header::after {
            content: '';
            position: absolute;
            inset: 0;
            background: radial-gradient(circle at 20% 20%, rgba(99, 102, 241, 0.45), transparent 55%),
                        radial-gradient(circle at 80% 0%, rgba(14, 165, 233, 0.35), transparent 50%);
        }

        .header-content {
            position: relative;
            z-index: 1;
            display: flex;
            justify-content: space-between;
            align-items: flex-end;
            gap: 16px;
            flex-wrap: wrap;
        }

        .header-text {
            display: flex;
            flex-direction: column;
            gap: 12px;
        }

        .header h1 {
            margin: 0;
            font-size: 2.6rem;
            font-weight: 700;
            letter-spacing: 0.04em;
        }

        .timestamp {
            font-size: 1rem;
            color: var(--text-secondary);
        }

        .header-actions {
            display: flex;
            gap: 12px;
            align-items: center;
        }

        .primary-button,
        .copy-button {
            border: none;
            cursor: pointer;
            font-family: 'Segoe UI', 'Inter', system-ui, sans-serif;
        }

        .primary-button {
            padding: 10px 20px;
            border-radius: 999px;
            background: var(--accent);
            color: #0f172a;
            font-weight: 600;
            letter-spacing: 0.02em;
            font-size: 0.95rem;
            transition: transform var(--transition-fast), box-shadow var(--transition-fast), opacity var(--transition-fast);
        }

        .primary-button:hover {
            transform: translateY(-2px);
            box-shadow: 0 14px 28px rgba(34, 211, 238, 0.25);
        }

        .primary-button:active {
            transform: translateY(0);
            opacity: 0.9;
        }

        .primary-button:focus-visible,
        .copy-button:focus-visible {
            outline: 2px solid rgba(94, 234, 212, 0.8);
            outline-offset: 2px;
        }

        .copy-button {
            padding: 6px 12px;
            border-radius: 999px;
            background: rgba(148, 163, 184, 0.16);
            color: var(--text-secondary);
            font-size: 0.72rem;
            font-weight: 600;
            text-transform: uppercase;
            letter-spacing: 0.16em;
            transition: background var(--transition-fast), color var(--transition-fast), transform var(--transition-fast);
        }

        .copy-button:hover {
            background: rgba(148, 163, 184, 0.28);
            color: var(--text-primary);
            transform: translateY(-1px);
        }

        .copy-button.copied {
            background: rgba(34, 197, 94, 0.25);
            color: #bbf7d0;
        }

        .summary {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
            gap: 18px;
            padding: 0 48px 36px;
            margin-top: 24px;
        }

        .summary-card {
            position: relative;
            display: block;
            width: 100%;
            padding: 24px;
            background: var(--bg-card);
            border-radius: var(--radius-md);
            border: 1px solid rgba(148, 163, 184, 0.18);
            box-shadow: var(--shadow-soft);
            transition: transform var(--transition-fast), box-shadow var(--transition-fast), border-color var(--transition-fast), outline-color var(--transition-fast);
            overflow: hidden;
            cursor: pointer;
            color: var(--text-primary);
            text-align: left;
            font: inherit;
            outline: none;
            appearance: none;
            -webkit-appearance: none;
        }

        .summary-card::after {
            content: '';
            position: absolute;
            inset: 0;
            border-radius: inherit;
            background: var(--accent);
            opacity: 0.08;
            transition: opacity var(--transition-fast);
        }

        .summary-card:hover,
        .summary-card:focus-visible {
            transform: translateY(-6px);
            box-shadow: 0 20px 40px rgba(15, 23, 42, 0.5);
            border-color: rgba(99, 102, 241, 0.45);
        }

        .summary-card:hover::after,
        .summary-card:focus-visible::after {
            opacity: 0.16;
        }

        .summary-card:focus-visible {
            outline: 2px solid rgba(94, 234, 212, 0.6);
            outline-offset: 3px;
        }

        .summary-card:active {
            transform: translateY(-2px);
            box-shadow: 0 16px 30px rgba(15, 23, 42, 0.45);
        }

        .summary-card-header {
            display: flex;
            justify-content: space-between;
            align-items: flex-start;
            gap: 12px;
        }

        .summary-card-header h3 {
            margin: 0;
            font-size: 0.85rem;
            text-transform: uppercase;
            letter-spacing: 0.18em;
            color: var(--text-secondary);
        }

        .summary-card p {
            position: relative;
            margin: 14px 0 0;
            font-size: 1.1rem;
            font-weight: 600;
            line-height: 1.5;
            color: var(--text-primary);
        }

        .copy-feedback {
            font-size: 0.7rem;
            color: rgba(148, 163, 184, 0.8);
            opacity: 0;
            transition: opacity var(--transition-fast);
        }

        .copy-feedback.active {
            opacity: 1;
        }

        .details {
            padding: 0 48px 48px;
            display: grid;
            gap: 32px;
        }

        .section {
            background: var(--bg-card);
            border-radius: var(--radius-md);
            border: 1px solid rgba(148, 163, 184, 0.16);
            box-shadow: var(--shadow-soft);
            overflow: hidden;
            transition: border-color var(--transition-fast), box-shadow var(--transition-fast);
        }

        .section.section-highlight {
            border-color: rgba(94, 234, 212, 0.6);
            box-shadow: 0 18px 40px rgba(15, 23, 42, 0.5), 0 0 0 2px rgba(34, 211, 238, 0.35);
        }

        .section-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 12px;
            padding: 24px 28px;
            background: rgba(148, 163, 184, 0.08);
            border-bottom: 1px solid rgba(148, 163, 184, 0.16);
        }

        .section-header h2 {
            margin: 0;
            font-size: 1.2rem;
            font-weight: 600;
            letter-spacing: 0.02em;
        }

        .section-actions {
            display: flex;
            align-items: center;
            gap: 8px;
        }

        table.kv-table {
            width: 100%;
            border-collapse: collapse;
        }

        table.kv-table tr {
            transition: background var(--transition-fast);
        }

        table.kv-table tr:nth-child(even) {
            background: rgba(148, 163, 184, 0.04);
        }

        table.kv-table tr:hover {
            background: rgba(99, 102, 241, 0.12);
        }

        table.kv-table th,
        table.kv-table td {
            padding: 18px 28px;
            text-align: left;
            vertical-align: top;
            border-bottom: 1px solid rgba(148, 163, 184, 0.12);
        }

        table.kv-table th {
            width: 240px;
            font-weight: 600;
            color: var(--text-secondary);
            text-transform: uppercase;
            letter-spacing: 0.12em;
            font-size: 0.78rem;
        }

        table.kv-table td {
            color: var(--text-primary);
            font-size: 0.95rem;
        }

        table.kv-table tr:last-child th,
        table.kv-table tr:last-child td {
            border-bottom: none;
        }

        .value-list {
            margin: 0;
            padding-left: 20px;
            display: grid;
            gap: 10px;
        }

        .value-list li {
            list-style: none;
            position: relative;
            padding-left: 16px;
            color: var(--text-primary);
            line-height: 1.5;
        }

        .value-list li::before {
            content: '';
            position: absolute;
            left: 0;
            top: 8px;
            width: 6px;
            height: 6px;
            border-radius: 50%;
            background: var(--accent);
        }

        .muted {
            color: var(--text-secondary);
        }

        .footer {
            padding: 24px 32px;
            text-align: center;
            border-top: 1px solid rgba(148, 163, 184, 0.14);
            color: var(--text-secondary);
            font-size: 0.85rem;
            background: rgba(15, 23, 42, 0.8);
        }

        @media (max-width: 768px) {
            body {
                padding: 16px;
            }

            .container {
                border-radius: 16px;
            }

            .header,
            .summary,
            .details {
                padding: 24px;
            }

            table.kv-table th,
            table.kv-table td {
                padding: 14px 20px;
            }
        }

        @media (prefers-reduced-motion: reduce) {
            * {
                transition: none !important;
            }
        }
    </style>
</head>
<body data-report-timestamp="$(Encode-Html $timestampFileFragment)">
    <div class="container">
        <div class="header">
            <div class="header-content">
                <div class="header-text">
                    <h1>PC Hardware Report</h1>
                    <div class="timestamp">Generated on $(Encode-Html $timestampDisplay)</div>
                </div>
                <div class="header-actions">
                    <button class="primary-button" type="button" id="export-txt">Export TXT</button>
                </div>
            </div>
        </div>

        <div class="summary">
            $(($summaryCards -join "`n"))
        </div>

        <div class="details">
            $(($sectionsHtml -join "`n"))
        </div>

        <div class="footer">
            Report generated by generate_hardware_report.ps1
        </div>
    </div>
    <script>
        (function () {
            const getActiveLanguage = () => document.documentElement.getAttribute('data-active-lang') || document.body.getAttribute('data-active-lang') || 'en';

            const normalizeText = (text) => (text || '').replace(/\s+/g, ' ').trim();

            const getLocaleText = (element) => {
                if (!element) { return ''; }
                const localeNodes = element.querySelectorAll('[data-lang]');
                if (localeNodes.length === 0) {
                    return element.textContent || '';
                }
                const activeLang = getActiveLanguage();
                const activeNode = element.querySelector('[data-lang="' + activeLang + '"]');
                if (activeNode) {
                    return activeNode.textContent || '';
                }
                const fallbackNode = element.querySelector('[data-lang]');
                return fallbackNode ? (fallbackNode.textContent || '') : (element.textContent || '');
            };

            const formatSummaryCardText = (card) => {
                const title = normalizeText(getLocaleText(card.querySelector('.summary-card-header h3')));
                const valueElement = card.querySelector('.summary-card-value');
                const value = normalizeText(getLocaleText(valueElement));
                return value ? (title + ': ' + value) : title;
            };

            const formatSectionText = (section) => {
                const lines = [];
                const title = normalizeText(getLocaleText(section.querySelector('.section-header h2')));
                if (title) {
                    lines.push(title);
                }
                section.querySelectorAll('table.kv-table tr').forEach((row) => {
                    const label = normalizeText(getLocaleText(row.querySelector('th')));
                    if (!label) { return; }
                    const valueCell = row.querySelector('td');
                    if (!valueCell) { return; }
                    const listItems = valueCell.querySelectorAll('ul.value-list li');
                    if (listItems.length > 0) {
                        lines.push(label + ':');
                        let hasContent = false;
                        listItems.forEach((item) => {
                            const itemText = normalizeText(getLocaleText(item));
                            if (itemText) {
                                lines.push('  - ' + itemText);
                                hasContent = true;
                            }
                        });
                        if (!hasContent) {
                            lines.push('  - N/A');
                        }
                    } else {
                        const valueText = normalizeText(getLocaleText(valueCell)) || 'N/A';
                        lines.push(label + ': ' + valueText);
                    }
                });
                return lines.join('\n');
            };

            const scrollToSection = (targetId) => {
                if (!targetId) { return; }
                const section = document.getElementById(targetId);
                if (!section) { return; }
                const reduceMotion = typeof window.matchMedia === 'function' && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
                try {
                    section.scrollIntoView({ behavior: reduceMotion ? 'auto' : 'smooth', block: 'start' });
                } catch (error) {
                    section.scrollIntoView(true);
                }
                section.classList.add('section-highlight');
                setTimeout(() => {
                    section.classList.remove('section-highlight');
                }, 1600);
                if (window.history && typeof window.history.replaceState === 'function') {
                    window.history.replaceState(null, '', '#' + targetId);
                }
            };

            const showFeedback = (button, success) => {
                const feedback = button.parentElement ? button.parentElement.querySelector('.copy-feedback') : null;
                if (feedback) {
                    feedback.textContent = success ? 'Copied' : 'Copy unavailable';
                    feedback.classList.add('active');
                    setTimeout(() => {
                        feedback.classList.remove('active');
                    }, 1800);
                }
                if (success) {
                    button.classList.add('copied');
                    setTimeout(() => {
                        button.classList.remove('copied');
                    }, 1200);
                }
            };

            const copyToClipboard = async (text) => {
                if (!text) { return false; }
                if (navigator.clipboard && window.isSecureContext) {
                    try {
                        await navigator.clipboard.writeText(text);
                        return true;
                    } catch (error) {
                        // fallback
                    }
                }
                const textarea = document.createElement('textarea');
                textarea.value = text;
                textarea.setAttribute('readonly', '');
                textarea.style.position = 'absolute';
                textarea.style.left = '-9999px';
                textarea.style.top = '-9999px';
                document.body.appendChild(textarea);
                textarea.select();
                let succeeded = false;
                try {
                    succeeded = document.execCommand('copy');
                } catch (error) {
                    succeeded = false;
                }
                document.body.removeChild(textarea);
                return succeeded;
            };

            document.querySelectorAll('.summary-card').forEach((card) => {
                card.addEventListener('click', () => {
                    const targetId = card.getAttribute('data-target');
                    if (targetId) {
                        scrollToSection(targetId);
                    }
                });
            });

            document.querySelectorAll('.section .copy-button').forEach((button) => {
                button.addEventListener('click', async () => {
                    const section = button.closest('.section');
                    if (!section) { return; }
                    const text = formatSectionText(section);
                    const success = await copyToClipboard(text);
                    showFeedback(button, success);
                });
            });

            const exportButton = document.getElementById('export-txt');
            if (exportButton) {
                exportButton.addEventListener('click', () => {
                    const lines = [];
                    const summaryCards = document.querySelectorAll('.summary-card');
                    if (summaryCards.length > 0) {
                        lines.push('Summary');
                        summaryCards.forEach((card) => {
                            lines.push(formatSummaryCardText(card));
                        });
                        lines.push('');
                    }
                    document.querySelectorAll('.section').forEach((section) => {
                        const sectionText = formatSectionText(section);
                        if (sectionText) {
                            if (lines.length > 0 && lines[lines.length - 1] !== '') {
                                lines.push('');
                            }
                            lines.push(sectionText);
                        }
                    });
                    const content = lines.join('\n');
                    const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
                    const url = URL.createObjectURL(blob);
                    const link = document.createElement('a');
                    link.href = url;
                    const timestamp = document.body.getAttribute('data-report-timestamp') || 'report';
                    const sanitized = timestamp.replace(/[^a-z0-9_-]/gi, '-');
                    link.download = 'pc_hardware_report_' + sanitized + '.txt';
                    document.body.appendChild(link);
                    link.click();
                    setTimeout(() => {
                        document.body.removeChild(link);
                        URL.revokeObjectURL(url);
                    }, 0);
                });
            }
        })();
    </script>
</body>
</html>
"@

# Save report
Write-Host "Saving report to: $OutputPath"
$encoding = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($OutputPath, $html, $encoding)

Write-Host "Report generated successfully: $OutputPath"

if (-not $NoOpen) {
    Write-Host 'Opening report in default browser...'
    Start-Process $OutputPath
}