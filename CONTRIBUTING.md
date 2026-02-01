# Contributing to QrCodeGen

Thank you for your interest in contributing to QrCodeGen. This document provides guidelines and instructions for contributing.

## Code of Conduct

Please be respectful and constructive in all interactions. We want this to be a welcoming environment for everyone.

## How to Contribute

### Reporting Bugs

If you find a bug, please open an issue with:

1. A clear, descriptive title
2. Steps to reproduce the issue
3. Expected vs actual behaviour
4. Your environment (OS, script version, PowerShell/Bash/Python version)
5. Any error messages or logs

### Suggesting Features

Feature requests are welcome. Please open an issue with:

1. A clear description of the feature
2. Use cases - why would this be useful?
3. Any implementation ideas you have

### Submitting Changes

1. **Fork the repository** and create your branch from `main`
2. **Make your changes** following the style guidelines below
3. **Test your changes** across platforms if possible
4. **Update documentation** if needed (README, inline comments)
5. **Submit a pull request** with a clear description of changes

## Style Guidelines

### PowerShell

- Use `PascalCase` for function names and parameters
- Use approved verbs for function names (Get-, Set-, New-, etc.)
- Include comment-based help for public functions
- Use `[CmdletBinding()]` for advanced functions
- Handle errors with try/catch blocks
- Use UK English spellings in comments

```powershell
function Get-ExampleData {
    <#
    .SYNOPSIS
        Brief description
    .DESCRIPTION
        Detailed description
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )
    # Implementation
}
```

### Bash

- Use `snake_case` for function and variable names
- Include function documentation comments
- Use `set -euo pipefail` for safety
- Quote variables to prevent word splitting
- Use `local` for function-scoped variables
- Use UK English spellings in comments

```bash
#######################################
# Brief description of the function
# Arguments:
#   $1 - Description of arg1
# Returns:
#   Description of return value
#######################################
example_function() {
    local arg1="$1"
    # Implementation
}
```

### Python

- Follow PEP 8 style guidelines
- Use type hints for function signatures
- Include docstrings for functions and classes
- Use `snake_case` for functions and variables
- Use `PascalCase` for classes
- Use UK English spellings in comments and docstrings

```python
def example_function(name: str, count: int = 1) -> Optional[str]:
    """
    Brief description.

    Args:
        name: Description of name parameter
        count: Description of count parameter

    Returns:
        Description of return value
    """
    # Implementation
```

## Development Setup

### Testing Locally

```bash
# Test Bash script
./scripts/bash/qrcodegen.sh --help
./scripts/bash/qrcodegen.sh general "test"

# Test Python script
python scripts/python/qrcodegen.py --help
python scripts/python/qrcodegen.py general "test"

# Test PowerShell script
pwsh -File scripts/powershell/QrCodeGen.ps1 -Mode general -Text "test"
```

### Running Linters

```bash
# Python
pip install ruff mypy
ruff check scripts/python/
mypy scripts/python/

# Bash
shellcheck scripts/bash/qrcodegen.sh

# PowerShell
Invoke-ScriptAnalyzer -Path scripts/powershell/QrCodeGen.ps1
```

## Pull Request Process

1. Ensure your code follows the style guidelines
2. Update the README.md if adding new features
3. Add or update tests if applicable
4. The PR will be reviewed by maintainers
5. Address any feedback and update your PR
6. Once approved, it will be merged

## Questions?

If you have questions, feel free to:

- Open an issue with your question
- Start a discussion in the repository

Thank you for contributing.
