Describe 'Move-StorageBlobs' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Get-StorageBlobs.ps1
        . $PSScriptRoot\..\Public\Compare-StorageBlobs.ps1
        . $PSScriptRoot\..\Public\Move-StorageBlobs.ps1

        $Params = @{ StorageAccountName = 'teststorage'; ResourceGroupName = 'testrg'; Container = 'test'; StorageAccountKey = 'ZmFrZQ==' }

        Mock Write-Host { }
        Mock New-AzStorageContext { }
        Mock Copy-AzStorageBlob { }
        Mock Remove-AzStorageBlob { }
        Mock Get-StorageBlobs {
            [PSCustomObject]@{ Name = 'Full/same.bak'; Length = 1000 }
            [PSCustomObject]@{ Name = 'FULL/same.bak'; Length = 1000 }
            [PSCustomObject]@{ Name = 'Full/different.bak'; Length = 1000 }
            [PSCustomObject]@{ Name = 'FULL/different.bak'; Length = 1001 }
            [PSCustomObject]@{ Name = 'Full/Full/new.bak'; Length = 1000 }
            [PSCustomObject]@{ Name = 'other/Full/ignored.bak'; Length = 1000 }
        }
    }

    It 'Should only remove the source when an identical size blob is in the destination' {
        Move-StorageBlobs @Params -SourcePrefix 'Full/' -DestinationPrefix 'FULL/'

        Should -Invoke Copy-AzStorageBlob -Exactly 0 -ParameterFilter { $SrcBlob -ceq 'Full/same.bak' }
        Should -Invoke Remove-AzStorageBlob -Exactly 1 -ParameterFilter { $Blob -ceq 'Full/same.bak' }
    }

    It 'Should copy a blob whose size differs, even by one byte' {
        Move-StorageBlobs @Params -SourcePrefix 'Full/' -DestinationPrefix 'FULL/'

        Should -Invoke Copy-AzStorageBlob -Exactly 1 -ParameterFilter { $SrcBlob -ceq 'Full/different.bak' -and $DestBlob -ceq 'FULL/different.bak' }
    }

    It 'Should only replace the leading prefix and ignore blobs outside it' {
        Move-StorageBlobs @Params -SourcePrefix 'Full/' -DestinationPrefix 'FULL/'

        Should -Invoke Copy-AzStorageBlob -Exactly 1 -ParameterFilter { $DestBlob -ceq 'FULL/Full/new.bak' }
        Should -Invoke Copy-AzStorageBlob -Exactly 2
        Should -Invoke Remove-AzStorageBlob -Exactly 3
        Should -Invoke Remove-AzStorageBlob -Exactly 0 -ParameterFilter { $Blob -clike 'FULL/*' -or $Blob -clike 'other/*' }
    }

    It 'Should not remove the source when the copy fails' {
        Mock Copy-AzStorageBlob { throw 'Copy failed' }

        Move-StorageBlobs @Params -SourcePrefix 'Full/' -DestinationPrefix 'FULL/' -ErrorAction SilentlyContinue

        Should -Invoke Remove-AzStorageBlob -Exactly 1
        Should -Invoke Remove-AzStorageBlob -Exactly 1 -ParameterFilter { $Blob -ceq 'Full/same.bak' }
    }

    It 'Should refuse to run when the prefixes are the same' {
        { Move-StorageBlobs @Params -SourcePrefix 'Full/' -DestinationPrefix 'Full/' } | Should -Throw '*must be different*'
        Should -Invoke Remove-AzStorageBlob -Exactly 0
    }

    It 'Should change nothing with -WhatIf' {
        Move-StorageBlobs @Params -SourcePrefix 'Full/' -DestinationPrefix 'FULL/' -WhatIf

        Should -Invoke Copy-AzStorageBlob -Exactly 0
        Should -Invoke Remove-AzStorageBlob -Exactly 0
    }
}
