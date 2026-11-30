$root = 'C:/Users/LENOVO/Downloads/SIMPONI/simponi_ukmpk/lib'
Get-ChildItem -Path $root -Recurse -Filter *.dart | ForEach-Object {
  $file = $_.FullName
  $i = 0
  Get-Content $file | ForEach-Object {
    $i++
    if ($_ -match 'Color\(') {
      Write-Output "$file:$i:$_"
    }
  }
}