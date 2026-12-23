Describe 'Invoke-ARMDeployment' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Invoke-ARMDeployment.ps1

        Mock Test-AzResourceGroupDeployment { }
        Mock New-AzResourceGroupDeployment { }
        Mock Get-AzResourceGroupDeploymentWhatIfResult { }

        $TemplateFile = Join-Path $TestDrive 'main.json'
        $DeployParams = @{ ResourceGroupName = 'testrg'; TemplateFile = $TemplateFile; RunDeployment = $true }

        @{
            parameters = @{
                pesterBool   = @{ type = 'bool'; defaultValue = $true }
                pesterInt    = @{ type = 'int'; defaultValue = 5 }
                pesterString = @{ type = 'string'; defaultValue = 'default' }
                pesterOff    = @{ type = 'bool'; defaultValue = $false }
            }
        } | ConvertTo-Json -Depth 5 | Set-Content $TemplateFile
    }

    Context 'Parameter file contains false, zero and empty values' {

        BeforeAll {
            @{
                parameters = @{
                    pesterBool   = @{ value = $false }
                    pesterInt    = @{ value = 0 }
                    pesterString = @{ value = '' }
                }
            } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $TestDrive 'main.parameters.json')
        }

        AfterAll {
            Remove-Item (Join-Path $TestDrive 'main.parameters.json')
        }

        It 'Should use the parameter file values instead of the template defaults' {
            Invoke-ARMDeployment @DeployParams | Out-Null

            Should -Invoke New-AzResourceGroupDeployment -Exactly 1 -ParameterFilter {
                $TemplateParameterObject.pesterBool -is [bool] -and $TemplateParameterObject.pesterBool -eq $false -and
                $TemplateParameterObject.pesterInt -is [int] -and $TemplateParameterObject.pesterInt -eq 0 -and
                $TemplateParameterObject.pesterString -is [string] -and $TemplateParameterObject.pesterString -eq ''
            }
        }
    }

    Context 'Template default values' {

        BeforeAll {
            $DefaultsTemplate = Join-Path $TestDrive 'defaults.json'
            @{
                parameters = @{
                    pesterLocation = @{ type = 'string'; defaultValue = '[resourceGroup().location]' }
                    pesterOff      = @{ type = 'bool'; defaultValue = $false }
                    pesterSecret   = @{ type = 'securestring'; defaultValue = 'not-a-real-secret' }
                }
            } | ConvertTo-Json -Depth 5 | Set-Content $DefaultsTemplate
            $DefaultsParams = @{ ResourceGroupName = 'testrg'; TemplateFile = $DefaultsTemplate }
        }

        It 'Should leave ARM to apply the defaults when deploying' {
            Invoke-ARMDeployment @DefaultsParams -RunDeployment | Out-Null

            Should -Invoke Test-AzResourceGroupDeployment -Exactly 1 -ParameterFilter { $TemplateParameterObject.Count -eq 0 }
            Should -Invoke New-AzResourceGroupDeployment -Exactly 1 -ParameterFilter { $TemplateParameterObject.Count -eq 0 }
        }

        It 'Should leave ARM to apply the defaults when generating the What If result' {
            Invoke-ARMDeployment @DefaultsParams | Out-Null

            Should -Invoke Get-AzResourceGroupDeploymentWhatIfResult -Exactly 1 -ParameterFilter { $TemplateParameterObject.Count -eq 0 }
        }

        It 'Should list the defaults, including false, without warning or showing secure values' {
            $Output = Invoke-ARMDeployment @DefaultsParams -WarningVariable Warnings -WarningAction SilentlyContinue | Out-String

            $Warnings | Should -BeNullOrEmpty
            $Output | Should -Match 'pesterLocation\s+TemplateDefaultValue\s+string\s+\[resourceGroup\(\)\.location\]'
            $Output | Should -Match 'pesterOff\s+TemplateDefaultValue\s+bool\s+False'
            $Output | Should -Not -Match 'not-a-real-secret'
        }

        It 'Should still pass a value that overrides a default expression' {
            Invoke-ARMDeployment @DefaultsParams -TemplateParams @{ pesterLocation = 'uksouth' } -RunDeployment | Out-Null

            Should -Invoke New-AzResourceGroupDeployment -Exactly 1 -ParameterFilter {
                $TemplateParameterObject.Count -eq 1 -and $TemplateParameterObject.pesterLocation -eq 'uksouth'
            }
        }
    }

    Context 'Environment variables' {

        AfterEach {
            Remove-Item Env:\pesterBool, Env:\pesterSecret -ErrorAction SilentlyContinue
        }

        It 'Should convert <Value> to <Expected> for a bool parameter' -ForEach @(
            @{ Value = '$false'; Expected = $false }
            @{ Value = 'false'; Expected = $false }
            @{ Value = '0'; Expected = $false }
            @{ Value = 'true'; Expected = $true }
        ) {
            $env:pesterBool = $Value
            Invoke-ARMDeployment @DeployParams | Out-Null

            Should -Invoke New-AzResourceGroupDeployment -Exactly 1 -ParameterFilter {
                $TemplateParameterObject.pesterBool -is [bool] -and $TemplateParameterObject.pesterBool -eq $Expected
            }
        }

        It 'Should convert the value to a securestring for a securestring parameter' {
            $SecureTemplate = Join-Path $TestDrive 'secure.json'
            @{ parameters = @{ pesterSecret = @{ type = 'securestring' } } } | ConvertTo-Json -Depth 5 | Set-Content $SecureTemplate
            $env:pesterSecret = 'not-a-real-secret'

            $Output = Invoke-ARMDeployment -ResourceGroupName 'testrg' -TemplateFile $SecureTemplate -RunDeployment | Out-String

            $Output | Should -Not -Match 'not-a-real-secret'
            Should -Invoke New-AzResourceGroupDeployment -Exactly 1 -ParameterFilter {
                $TemplateParameterObject.pesterSecret -is [securestring] -and
                [Net.NetworkCredential]::new('', $TemplateParameterObject.pesterSecret).Password -eq 'not-a-real-secret'
            }
        }
    }

    Context '-WhatIf and -Confirm' {

        It 'Should generate the What If result instead of deploying when -WhatIf is used with -RunDeployment' {
            Invoke-ARMDeployment @DeployParams -WhatIf | Out-Null

            Should -Invoke Get-AzResourceGroupDeploymentWhatIfResult -Exactly 1
            Should -Invoke New-AzResourceGroupDeployment -Exactly 0
        }

        It 'Should still create the artifacts SAS token with -WhatIf' {
            $ArtifactsTemplate = Join-Path $TestDrive 'artifacts.json'
            @{
                parameters = @{ _artifactsLocation = @{ type = 'string' }; _artifactsLocationSasToken = @{ type = 'securestring' } }
            } | ConvertTo-Json -Depth 5 | Set-Content $ArtifactsTemplate

            Mock Get-AzStorageAccountKey { [PSCustomObject]@{ Value = 'ZmFrZQ==' } } -RemoveParameterValidation ResourceGroupName, Name
            Mock New-AzStorageContext { }
            Mock Get-AzStorageContainer {
                [PSCustomObject]@{ Name = 'files'; CloudBlobContainer = [PSCustomObject]@{ Uri = [uri]'https://fake.blob.core.windows.net/files' } }
            }
            Mock New-AzStorageContainerSASToken { 'fake-sas' }

            $env:ARMSupportFilesRGName, $env:StorageAccount, $env:StorageContainer = 'testrg', 'fake', 'files'
            try {
                Invoke-ARMDeployment -ResourceGroupName 'testrg' -TemplateFile $ArtifactsTemplate -WhatIf | Out-Null
            }
            finally {
                Remove-Item Env:\ARMSupportFilesRGName, Env:\StorageAccount, Env:\StorageContainer
            }

            Should -Invoke New-AzStorageContainerSASToken -Exactly 1 -ParameterFilter { $PesterBoundParameters.WhatIf -eq $false }
            Should -Invoke Get-AzResourceGroupDeploymentWhatIfResult -Exactly 1
        }

        It 'Should deploy without prompting by default' {
            (Get-Command Invoke-ARMDeployment).ScriptBlock.Attributes.ConfirmImpact | Should -Not -Contain 'High'
            Invoke-ARMDeployment @DeployParams | Out-Null

            Should -Invoke New-AzResourceGroupDeployment -Exactly 1
            Should -Invoke Get-AzResourceGroupDeploymentWhatIfResult -Exactly 0
        }
    }

    Context 'Validation' {

        It 'Should not deploy when validation returns errors' {
            Mock Test-AzResourceGroupDeployment { [PSCustomObject]@{ Message = 'Template is bad'; Details = $null } }

            Invoke-ARMDeployment @DeployParams -ErrorVariable Errors -ErrorAction SilentlyContinue | Out-Null

            $Errors.Exception.Message | Should -Contain 'Validation failed.'
            Should -Invoke New-AzResourceGroupDeployment -Exactly 0
        }

        It 'Should not deploy when the validation check itself fails' {
            Mock Test-AzResourceGroupDeployment { Write-Error 'Not authorised' }

            { Invoke-ARMDeployment @DeployParams -ErrorAction SilentlyContinue } | Should -Throw 'Not authorised'
            Should -Invoke New-AzResourceGroupDeployment -Exactly 0
        }
    }
}
