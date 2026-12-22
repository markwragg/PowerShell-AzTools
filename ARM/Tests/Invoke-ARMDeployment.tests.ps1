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

        It 'Should use the defaults, including false, without warning' {
            Invoke-ARMDeployment @DeployParams -WarningVariable Warnings -WarningAction SilentlyContinue | Out-Null

            $Warnings | Should -BeNullOrEmpty
            Should -Invoke New-AzResourceGroupDeployment -Exactly 1 -ParameterFilter {
                $TemplateParameterObject.pesterBool -eq $true -and
                $TemplateParameterObject.pesterInt -eq 5 -and
                $TemplateParameterObject.ContainsKey('pesterOff') -and $TemplateParameterObject.pesterOff -eq $false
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
