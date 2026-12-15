@{
    Severity     = @('Error', 'Warning')
    ExcludeRules = @(
        'PSAvoidUsingWriteHost'                        # it is an interactive script
        'PSAvoidUsingInvokeExpression'                 # how fnm and Oh My Posh load
        'PSUseSingularNouns'
        'PSUseShouldProcessForStateChangingFunctions'  # -DryRun covers this
        'PSUseDeclaredVarsMoreThanAssignments'         # confused by script-wide variables
        'PSReviewUnusedParameter'                      # confused by script-wide parameters
    )
    Rules        = @{
        PSUseConsistentIndentation = @{ Enable = $true; IndentationSize = 4; Kind = 'space' }
        PSPlaceOpenBrace           = @{ Enable = $true; OnSameLine = $true; NewLineAfter = $false; IgnoreOneLineBlock = $true }
        PSUseCompatibleSyntax      = @{ Enable = $true; TargetVersions = @('5.1') }
    }
}
