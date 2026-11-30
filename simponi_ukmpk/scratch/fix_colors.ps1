$root = 'C:/Users/LENOVO/Downloads/SIMPONI/simponi_ukmpk/lib'
$replacements = @{
    'Color\(0xFF999999\)' = 'AppTheme.lightGray';
    'Color\(0xFF777777\)' = 'AppTheme.lightGray';
    'Color\(0xFF666666\)' = 'AppTheme.lightGray';
    'Color\(0xFFCCCCCC\)' = 'AppTheme.lightGray';
    'Color\(0xFFDDDDDD\)' = 'AppTheme.lightGray';
    'Color\(0xFF555555\)' = 'AppTheme.deepNavy';
}
Get-ChildItem -Path $root -Recurse -Include *.dart | ForEach-Object {
    $file = $_.FullName
    $content = Get-Content $file -Raw
    $original = $content
    foreach ($pattern in $replacements.Keys) {
        $content = [regex]::Replace($content, $pattern, $replacements[$pattern])
    }
    if ($content -ne $original) {
        Set-Content -Path $file -Value $content -Encoding utf8
        Write-Output "Modified $file"
    }
}
