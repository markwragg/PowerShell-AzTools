Function Get-AppInsightsUsage {
    <#
        .SYNOPSIS
            Returns the retention, cap and usage information for one or more AppInsights accounts.
    #>
    [cmdletbinding()]
    Param(
        # Optional: One or more AppInsights resource names
        [string[]]
        $Name
    )

    $AppInsights = Get-AzApplicationInsights

    If ($Name) { $AppInsights = $AppInsights | Where-Object { $_.Name -in $Name } }

    ForEach ($AI in $AppInsights) {
        # The -Full output includes the daily cap and retention
        $Component = Get-AzApplicationInsights -ResourceGroupName $AI.ResourceGroupName -Name $AI.Name -Full

        # Get last 24 hours of usage, using the signed in account so that an API key isn't needed
        $Query = 'systemEvents
            | where timestamp >= ago(24h)
            | where type == "Billing"
            | extend BillingTelemetryType = tostring(dimensions["BillingTelemetryType"])
            | extend BillingTelemetrySizeInBytes = todouble(measurements["BillingTelemetrySize"])
            | summarize sum(BillingTelemetrySizeInBytes)'

        $QueryParams = @{
            Method     = 'GET'
            Uri        = "https://api.applicationinsights.io/v1/apps/$($AI.AppId)/query?query=$([uri]::EscapeDataString($Query))"
            ResourceId = 'https://api.applicationinsights.io'
        }
        $Response = Invoke-AzRestMethod @QueryParams

        # Invoke-AzRestMethod doesn't return an error for an unsuccessful response
        $Usage = if ($Response.StatusCode -eq 200) {
            $Content = $Response.Content | ConvertFrom-Json
            [Math]::Round($Content.tables[0].rows[0][0] / 1GB, 2)
        }
        else {
            Write-Error "Could not get the usage of $($AI.Name) (status code $($Response.StatusCode)): $($Response.Content)"
        }

        [pscustomobject]@{
            Name          = $AI.Name
            ResourceGroup = $AI.ResourceGroupName
            Retention     = $Component.RetentionInDays
            DailyCap      = $Component.Cap
            Usage         = $Usage
        }
    }
}