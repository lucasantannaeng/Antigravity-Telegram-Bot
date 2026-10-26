# Antigravity Telegram Bot - Task Scheduler Registration for 24/7 Persistence
# Registers a scheduled task that runs at logon under the current user profile with watchdog supervisor

$ErrorActionPreference = "Stop"

$TaskName = "AntigravityTelegramBot_24_7"
$BotDir = "D:\Projetos\1.Autorais\Antigravity-Telegram-Bot"
$VbsScript = "$BotDir\run-hidden.vbs"

Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Antigravity Telegram Bot - 24/7 Task Scheduler Setup" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan

# Remove existing task if present
$existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($existingTask) {
    Write-Host "Removendo tarefa existente: $TaskName" -ForegroundColor Yellow
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
}

# Create action: run the VBS script silently in supervised mode
$action = New-ScheduledTaskAction -Execute "wscript.exe" -Argument "`"$VbsScript`" --supervise"

# Trigger: At logon of current user
$trigger = New-ScheduledTaskTrigger -AtLogOn

# Settings: Run on battery, start when available, restart on failure, infinite execution limit
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Hours 0) `
    -RestartCount 5 `
    -RestartInterval (New-TimeSpan -Minutes 1) `
    -Priority 7

# Register task under current user profile (essential for %USERPROFILE%, Gemini/Antigravity auth tokens)
$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name

try {
    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $action `
        -Trigger $trigger `
        -Settings $settings `
        -User $currentUser `
        -RunLevel Highest `
        -Force
    
    Write-Host "✅ Tarefa '$TaskName' registrada com sucesso para: $currentUser (RunLevel Highest)!" -ForegroundColor Green
} catch {
    Write-Host "⚠️ Não foi possível registrar com RunLevel Highest. Registrando em nível padrão..." -ForegroundColor Yellow
    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $action `
        -Trigger $trigger `
        -Settings $settings `
        -User $currentUser `
        -Force
    Write-Host "✅ Tarefa '$TaskName' registrada com sucesso para: $currentUser (RunLevel Standard)!" -ForegroundColor Green
}

Write-Host "   - Executa no logon de: $currentUser" -ForegroundColor Gray
Write-Host "   - Watchdog Supervisor: --supervise" -ForegroundColor Gray
Write-Host "   - Auto-restart em falha (5 tentativas, 1 min)" -ForegroundColor Gray
Write-Host "   - Sem restrição de rede no boot (aguarda via wait_for_network)" -ForegroundColor Gray

# Start the scheduled task immediately
try {
    Start-ScheduledTask -TaskName $TaskName
    Write-Host "🚀 Tarefa iniciada no Task Scheduler!" -ForegroundColor Green
} catch {
    Write-Host "⚠️ Falha ao disparar tarefa imediatamente: $_" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Verificação:" -ForegroundColor Cyan
Get-ScheduledTask -TaskName $TaskName | Select-Object TaskName, State, Triggers, Settings | Format-List
