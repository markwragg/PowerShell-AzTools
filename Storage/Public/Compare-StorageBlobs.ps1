function Compare-StorageBlobs {
    <#
    .SYNOPSIS
        Compares Blobs from one path to another within the same storage container to show those that contain matching file names.

    .EXAMPLE
        Compare-StorageBlobs -StorageAccountName 'mystorageaccount' -Container 'mycontainer' -Prefix 'Full/' -ComparePrefix 'FULL/'
    #>
    [cmdletbinding()]
    param(
        [parameter(Mandatory)]
        [string]
        $StorageAccountName,

        # Optional: If not provided, the storage account is looked up by name in the current subscription.
        [string]
        $ResourceGroupName,

        [parameter(Mandatory)]
        [string]
        $Container,

        [string]
        $Prefix = 'Tlog/',

        [string]
        $ComparePrefix = 'TLOG/'
    )

    $Blobs = Get-StorageBlobs -StorageAccountName $StorageAccountName -ResourceGroupName $ResourceGroupName -Container $Container -Prefix '' -Limit 100000

    $RootBlobs = $Blobs | Where-Object { $_.Name.StartsWith($Prefix, [StringComparison]::Ordinal) }
    $CompareBlobs = $Blobs | Where-Object { $_.Name.StartsWith($ComparePrefix, [StringComparison]::Ordinal) }

    foreach ($Blob in $RootBlobs) {

        # The name this blob would have under the compare prefix. Blob names are case sensitive.
        $CompareName = $ComparePrefix + $Blob.Name.Substring($Prefix.Length)
        $MatchedBlob = $CompareBlobs | Where-Object { $_.Name -ceq $CompareName }

        $DatePattern = [Regex]::new('\d\d\d\d_\d\d_\d\d')
        $DateMatch = $DatePattern.Matches($Blob.name)
        $BlobDate = if ($DateMatch) {
            (Get-Date ($DateMatch.Value -replace '_', '-')).ToShortDateString()
        }      

        [PSCustomObject]@{
            Name          = $Blob.Name
            SizeInMB      = [math]::Round($Blob.Length / 1MB, 4)
            Matched       = [bool]$MatchedBlob
            Match         = $MatchedBlob.name
            MatchSizeInMB = [math]::Round($MatchedBlob.Length / 1MB, 4)
            SameSize      = [bool]$MatchedBlob -and $MatchedBlob.Length -eq $Blob.Length
            Date          = $BlobDate
        }
    }
}
