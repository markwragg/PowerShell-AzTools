Describe 'Get-VmCertificateExists' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Get-VmCertificateExists.ps1

        # Runs the remote script block in a new runspace, where (as on a remote computer) only $using: variables have a value.
        # Get-ChildItem is replaced with a function that returns the path it was asked to search as the certificate subject.
        Mock Invoke-Command {
            $Remote = [powershell]::Create()
            try {
                'CommonName', 'CertPath', 'CertificateStore' | ForEach-Object {
                    $Remote.Runspace.SessionStateProxy.SetVariable("Using_$_", (Get-Variable $_ -ValueOnly -ErrorAction SilentlyContinue))
                }
                $FakeGetChildItem = 'function Get-ChildItem ($Path, [switch]$Recurse) { [pscustomobject]@{ Subject = "CN=test $Path"; PSParentPath = "x::y"; Thumbprint = "ABC" } };'
                $Remote.AddScript($FakeGetChildItem + ($ScriptBlock.ToString() -replace '\$using:', '$Using_')).Invoke()
            }
            finally {
                $Remote.Dispose()
            }
        }
    }

    It 'Should search the <_> store when specified' -ForEach 'LocalMachine', 'CurrentUser' {
        $Result = Get-VmCertificateExists -ComputerName 'vm1' -CommonName 'test' -CertificateStore $_

        $Result.Exists | Should -BeTrue
        $Result.Subject | Should -Be "CN=test Cert:\$_"
    }

    It 'Should search the LocalMachine store by default' {
        (Get-VmCertificateExists -ComputerName 'vm1' -CommonName 'test').Subject | Should -Be 'CN=test Cert:\LocalMachine'
    }
}
