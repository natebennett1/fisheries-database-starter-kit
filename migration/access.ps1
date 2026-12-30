# Rebuild a fictional Access file, close it and read its typed fields back.
param([Parameter(Mandatory=$true)][string]$OutputDir)
$ErrorActionPreference = 'Stop'
$ci = [Globalization.CultureInfo]::InvariantCulture
$tables = @{
    Handling = 'HandlingID LONG PRIMARY KEY, FishCode TEXT(10), SpeciesName TEXT(40), CaughtOn DATETIME, Station TEXT(20), LengthCM DOUBLE, TagCode TEXT(20), SampleCode TEXT(20), StockCode TEXT(20)'
    Antenna = 'RowID LONG PRIMARY KEY, EventID LONG, Station TEXT(20), ReadTime DATETIME, TagCode TEXT(20)'
    StationDay = 'Station TEXT(20), SurveyDay DATETIME, CompleteDay BIT'
}
$file = Join-Path $OutputDir 'synthetic.accdb'
$engine = New-Object -ComObject DAO.DBEngine.120
$db = $engine.CreateDatabase($file, ';LANGID=0x0409;CP=1252;COUNTRY=0', 128)
try {
    foreach ($name in $tables.Keys) {
        $db.Execute("CREATE TABLE [$name] ($($tables[$name]))", 128)
        foreach ($row in (Import-Csv "$PSScriptRoot/exports/$name.csv")) {
            $values = foreach ($p in $row.PSObject.Properties) {
                if ($p.Value -eq '') { 'NULL'; continue }
                switch ($p.Name) {
                    { $_ -in 'HandlingID','RowID','EventID','CompleteDay' } { [int]$p.Value }
                    'LengthCM' { [double]::Parse($p.Value, $ci).ToString($ci) }
                    { $_ -in 'ReadTime','CaughtOn','SurveyDay' } {
                        [datetime]::Parse($p.Value, $ci).ToString('#MM/dd/yyyy HH:mm:ss#', $ci)
                    }
                    default { "'" + $p.Value.Replace("'","''") + "'" }
                }
            }
            $db.Execute("INSERT INTO [$name] VALUES ($($values -join ','))", 128)
        }
    }
} finally { $db.Close() }

$db = $engine.OpenDatabase($file, $false, $true)
try {
    foreach ($name in $tables.Keys) {
        $rs = $db.OpenRecordset("SELECT * FROM [$name] ORDER BY 1, 2", 4)
        $names = foreach ($i in 0..($rs.Fields.Count-1)) { $rs.Fields.Item($i).Name }
        $lines = @($names -join ',')
        while (!$rs.EOF) {
            $cells = foreach ($key in $names) {
                $f = $rs.Fields.Item($key)
                $v = $f.Value
                if ($null -eq $v -or $v -is [DBNull]) { ''; continue }
                switch ($f.Type) {
                    1 { if ($v) { '-1' } else { '0' } }
                    7 { $v.ToString('0.0', $ci) }
                    8 { if ($key -eq 'ReadTime') { $v.ToString('yyyy-MM-ddTHH:mm:ss', $ci) }
                        else { $v.ToString('yyyy-MM-dd', $ci) } }
                    default { [string]$v }
                }
            }
            # Fixture tokens contain no CSV delimiters or quotes.
            $lines += ($cells -join ',')
            $rs.MoveNext()
        }
        $rs.Close()
        [IO.File]::WriteAllLines((Join-Path $OutputDir "$name.csv"), [string[]]$lines, [Text.UTF8Encoding]::new($false))
    }
} finally { $db.Close() }
