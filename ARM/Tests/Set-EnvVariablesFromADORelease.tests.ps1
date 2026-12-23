Describe 'Set-EnvVariablesFromADORelease' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Set-EnvVariablesFromADORelease.ps1

        $PAT = ConvertTo-SecureString 'fake-token' -AsPlainText -Force
        $Params = @{ Account = 'org'; ProjectName = 'project'; ReleaseName = 'release'; Environment = 'Test'; PAT = $PAT }

        Mock Set-VSTeamAccount { }
        Mock Get-VSTeamReleaseDefinition -RemoveParameterValidation ProjectName {
            [PSCustomObject]@{
                Id           = 1
                Name         = 'release'
                Variables    = [PSCustomObject]@{ pesterRelease = [PSCustomObject]@{ value = 'hush-release' } }
                Environments = @(
                    [PSCustomObject]@{
                        Name           = 'Test'
                        variableGroups = @(7)
                        Variables      = [PSCustomObject]@{
                            pesterStage = [PSCustomObject]@{ value = 'hush-stage' }
                            pesterUrl   = [PSCustomObject]@{ value = 'https://$(pesterStage)/' }
                        }
                    }
                )
            }
        }
        Mock Get-VSTeamVariableGroup -RemoveParameterValidation ProjectName {
            [PSCustomObject]@{
                Variables = [PSCustomObject]@{
                    pesterGroup    = [PSCustomObject]@{ value = 'hush-group' }
                    pesterGroupUrl = [PSCustomObject]@{ value = 'https://$(pesterGroup)/' }
                }
            }
        }
    }

    AfterEach {
        Remove-Item Env:\pesterRelease, Env:\pesterStage, Env:\pesterUrl, Env:\pesterGroup, Env:\pesterGroupUrl -ErrorAction SilentlyContinue
    }

    It 'Should create the environment variables' {
        Set-EnvVariablesFromADORelease @Params | Out-Null

        $env:pesterRelease | Should -Be 'hush-release'
        $env:pesterUrl | Should -Be 'https://hush-stage/'
        $env:pesterGroupUrl | Should -Be 'https://hush-group/'
    }

    It 'Should not write variable values to any output, including verbose' {
        $Output = Set-EnvVariablesFromADORelease @Params -Verbose *>&1 | Out-String

        $Output | Should -Match 'Creating Env:\\pesterStage'
        $Output | Should -Not -Match 'hush'
    }

    It 'Should keep the personal access token as a securestring' {
        Set-EnvVariablesFromADORelease @Params | Out-Null

        (Get-Command Set-EnvVariablesFromADORelease).Parameters.PAT.ParameterType | Should -Be ([securestring])
        Should -Invoke Set-VSTeamAccount -Exactly 1 -ParameterFilter { $SecurePersonalAccessToken -is [securestring] }
    }
}
