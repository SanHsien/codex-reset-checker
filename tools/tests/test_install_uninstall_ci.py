from __future__ import annotations

from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools" / "test_install_uninstall.ps1"
WORKFLOW = ROOT / ".github" / "workflows" / "ci.yml"


def test_ci_install_script_is_guarded_and_restores_state() -> None:
    text = SCRIPT.read_text(encoding="utf-8")

    for marker in (
        "GITHUB_ACTIONS = 'true'",
        "CI_INSTALL_REPOSITORY = 'SanHsien/codex-reset-checker'",
        "CI_INSTALL_EVENT = 'push'",
        "CI_INSTALL_REF = 'refs/heads/main'",
        "CI_INSTALL_RUNNER_ENVIRONMENT = 'github-hosted'",
        "CI_INSTALL_RUNNER_OS = 'Windows'",
        "CI_INSTALL_SERVER_URL = 'https://github.com'",
        "dist\\codex-reset-checker.exe",
        "-NoDesktopShortcut",
        "Set-RegistryValueSnapshot 'Environment' 'Path' $environmentSnapshot",
        "$env:RUNNER_ENVIRONMENT -ceq 'github-hosted'",
        "foreach ($pass in 1..2)",
        "$originalEntry;$bin",
        "Assert-RegistryValueRestored 'Environment' 'Path'",
        "& $uninstallScript -InstallDir $installDir",
        "finally {",
        "INSTALL_UNINSTALL_CI_GREEN",
    ):
        assert marker in text, f"missing safety/verification marker: {marker}"

    assert "Shell Folders" not in text
    assert "Invoke-WebRequest" not in text
    assert "auth.json" not in text
    assert "--reset" not in text


def test_ci_workflow_runs_install_script_only_for_allowed_main_push() -> None:
    text = WORKFLOW.read_text(encoding="utf-8")
    step = """      - name: Install/uninstall packed dist in guarded temp profile
        if: github.repository == 'SanHsien/codex-reset-checker' && github.event_name == 'push' && github.ref == 'refs/heads/main' && runner.os == 'Windows' && runner.environment == 'github-hosted'
"""

    assert step in text
    assert "CI_INSTALL_REPOSITORY: ${{ github.repository }}" in text
    assert "CI_INSTALL_EVENT: ${{ github.event_name }}" in text
    assert "CI_INSTALL_REF: ${{ github.ref }}" in text
    assert "CI_INSTALL_RUNNER_ENVIRONMENT: ${{ runner.environment }}" in text
    assert "CI_INSTALL_RUNNER_OS: ${{ runner.os }}" in text
    assert "CI_INSTALL_SERVER_URL: ${{ github.server_url }}" in text
    assert "pwsh -NoProfile -NonInteractive -File tools/test_install_uninstall.ps1" in text
