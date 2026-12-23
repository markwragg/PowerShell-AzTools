Describe 'Get-AppInsightsUsage' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Get-AppInsightsUsage.ps1

        # These all make changes, so the cmdlet should never call them
        Mock Set-AzApplicationInsightsDailyCap { }
        Mock New-AzApplicationInsightsApiKey { }
        Mock Remove-AzApplicationInsightsApiKey { }

        Mock Get-AzApplicationInsights {
            [PSCustomObject]@{ Name = 'ai1'; ResourceGroupName = 'testrg'; AppId = 'app-1'; Cap = 5; RetentionInDays = 90 }
        }
        Mock Invoke-AzRestMethod {
            [PSCustomObject]@{ StatusCode = 200; Content = '{"tables":[{"name":"PrimaryResult","columns":[{"name":"sum_"}],"rows":[[2684354560]]}]}' }
        }
    }

    It 'Should return the usage, cap and retention' {
        $Result = Get-AppInsightsUsage

        $Result.Name | Should -Be 'ai1'
        $Result.Usage | Should -Be 2.5
        $Result.DailyCap | Should -Be 5
        $Result.Retention | Should -Be 90
    }

    It 'Should only read, using the signed in account' {
        Get-AppInsightsUsage | Out-Null

        Should -Invoke Set-AzApplicationInsightsDailyCap -Exactly 0
        Should -Invoke New-AzApplicationInsightsApiKey -Exactly 0
        Should -Invoke Remove-AzApplicationInsightsApiKey -Exactly 0
        Should -Invoke Invoke-AzRestMethod -Exactly 1 -ParameterFilter {
            $Method -eq 'GET' -and $ResourceId -eq 'https://api.applicationinsights.io' -and "$Uri" -like 'https://api.applicationinsights.io/v1/apps/app-1/query*'
        }
    }

    It 'Should report an error, not zero usage, when the query fails' {
        Mock Invoke-AzRestMethod { [PSCustomObject]@{ StatusCode = 403; Content = 'Forbidden' } }

        $Result = Get-AppInsightsUsage -ErrorVariable Errors -ErrorAction SilentlyContinue

        "$Errors" | Should -Match '403'
        $Result.Usage | Should -BeNullOrEmpty
        $Result.DailyCap | Should -Be 5
    }
}
