<#
.SYNOPSIS
    Tests that the Terraform input variables exist as Azure DevOps library variables.
#>
param(
    $TfVarsPath = $pwd,

    $VariableGroupName
)

Describe 'Azure DevOps library variables' {

    BeforeDiscovery {
        $tfvarsJson = Get-Content (Join-Path $TfVarsPath 'main.tfvars.json') | ConvertFrom-Json
        $tfvars = ($tfvarsJson.psobject.properties | Where-Object { $_.MemberType -eq 'NoteProperty' }) | Select-Object name, value

        # Remove the variable placeholder characters
        foreach ($tfvar in $tfvars) {
            $tfvar.Value = $tfvar.Value.replace('${', '').replace('}', '')
        }

        $variableGroups = az pipelines variable-group list --group-name $VariableGroupName | ConvertFrom-Json

        # Return a list of all Azure DevOps secret variables from the variable groups
        $secretVariables = foreach ($variableGroup in $variableGroups) {

            $variables = $variableGroup.variables
            $variableNames = ($variables.psobject.properties | Where-Object { $_.MemberType -eq 'NoteProperty' }).name

            foreach ($variableName in $variableNames) {
                if ($variables.$variableName.isSecret) {
                    $variableName
                }
            }
        }

        # Remove duplicates from the list of secret variables
        $secretVariables = $secretVariables | Sort-Object -Unique
    }

    Context 'Library variable group <_.name>' -ForEach $variableGroups {

        BeforeAll {
            $variableGroup = $_
            $variables = $variableGroup.variables
        }

        It '<_> should exist in the variable group' -ForEach $tfvars.value {
            $variableName = $_
            $variables.$variableName | Should -Not -BeNullOrEmpty
        }

        It '<_> non-secret variable should have a value' -ForEach ($tfvars.value | Where-Object { $_ -notin $secretVariables }) {
            $variableName = $_
            $variables.$variableName.value | Should -Not -BeNullOrEmpty
        }

        It '<_> secret variable should not have a value' -ForEach ($tfvars.value | Where-Object { $_ -in $secretVariables }) {
            $variableName = $_
            $variables.$variableName.value | Should -BeNullOrEmpty
        }
    }
}