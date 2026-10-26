' =============================================================================
' Antigravity Telegram Bot - Hidden Launcher & Watchdog Helper (run-hidden.vbs)
' =============================================================================
' Usage:
'   wscript.exe //B //Nologo "D:\Projetos\1.Autorais\Antigravity-Telegram-Bot\run-hidden.vbs" [--force] [--supervise]
'
' Features:
'   - Single-instance WMI pre-check (avoids redundant Python spawns from 5-min Scheduled Task or Startup race)
'   - UTF-8 & unbuffered process environment hardening (PYTHONIOENCODING, PYTHONUTF8, PYTHONUNBUFFERED)
'   - Multi-path Python executable resolution with fallback
'   - Post-launch liveness verification & automatic retry on transient boot failure
'   - Optional --supervise loop for continuous crash recovery
'   - Structured diagnostic logging in logs\launcher.log
' =============================================================================
Option Explicit

Const SW_HIDE = 0
Const FOR_APPENDING = 8
Const DEFAULT_BOT_DIR = "D:\Projetos\1.Autorais\Antigravity-Telegram-Bot"
Const MAX_RAPID_CRASHES = 5

Dim fso, sh, env
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh = CreateObject("WScript.Shell")
Set env = sh.Environment("PROCESS")

Dim botDir, botScript, pythonExe, logDir, logFile
botDir = ResolveBotDir(fso)
botScript = fso.BuildPath(botDir, "bot.py")
logDir = fso.BuildPath(botDir, "logs")
logFile = fso.BuildPath(logDir, "launcher.log")

If Not fso.FileExists(botScript) Then
    WriteLog fso, logDir, logFile, "ERROR", "Target script not found: " & botScript
    WScript.Quit 1
End If

pythonExe = ResolvePythonExe(fso, botDir)
If Len(pythonExe) = 0 Then
    WriteLog fso, logDir, logFile, "ERROR", "No usable Python interpreter found for " & botScript
    WScript.Quit 1
End If

Dim forceLaunch, superviseMode
forceLaunch = HasArg("--force")
superviseMode = HasArg("--supervise") Or HasArg("--wait")

' Harden process environment for child python.exe and all tool subprocesses
env.Item("PYTHONIOENCODING") = "utf-8"
env.Item("PYTHONUTF8") = "1"
env.Item("PYTHONUNBUFFERED") = "1"
env.Item("NO_COLOR") = "1"

sh.CurrentDirectory = botDir

If Not forceLaunch Then
    If IsBotRunning(botDir) Then
        WScript.Quit 0
    End If
End If

Dim cmdLine
cmdLine = Quote(pythonExe) & " " & Quote(botScript)

If superviseMode Then
    RunSupervised fso, sh, logDir, logFile, botDir, cmdLine
Else
    RunDetachedWithVerify fso, sh, logDir, logFile, botDir, cmdLine
End If

WScript.Quit 0

' -----------------------------------------------------------------------------
' Helpers
' -----------------------------------------------------------------------------

Function ResolveBotDir(fsoObj)
    Dim scriptDir
    On Error Resume Next
    scriptDir = fsoObj.GetParentFolderName(WScript.ScriptFullName)
    On Error GoTo 0
    If Len(scriptDir) > 0 And fsoObj.FileExists(fsoObj.BuildPath(scriptDir, "bot.py")) Then
        ResolveBotDir = scriptDir
    Else
        ResolveBotDir = DEFAULT_BOT_DIR
    End If
End Function

Function ResolvePythonExe(fsoObj, baseDir)
    Dim candidates(3), i
    candidates(0) = "C:\Python314\python.exe"
    candidates(1) = fsoObj.BuildPath(baseDir, ".venv\Scripts\python.exe")
    candidates(2) = "D:\hermes\tools\python-3.14.7-win32-x64\python.exe"
    candidates(3) = "python.exe"

    For i = 0 To UBound(candidates)
        If i < 3 Then
            If fsoObj.FileExists(candidates(i)) Then
                ResolvePythonExe = candidates(i)
                Exit Function
            End If
        Else
            ResolvePythonExe = candidates(i)
            Exit Function
        End If
    Next
    ResolvePythonExe = ""
End Function

Function HasArg(flagName)
    Dim i, arg
    HasArg = False
    For i = 0 To WScript.Arguments.Count - 1
        arg = LCase(Trim(WScript.Arguments(i)))
        If arg = LCase(flagName) Then
            HasArg = True
            Exit Function
        End If
    Next
End Function

Function Quote(val)
    Quote = """" & val & """"
End Function

Function IsBotRunning(targetDir)
    On Error Resume Next
    Dim wmi, procs, proc, cmd, normTarget
    IsBotRunning = False
    normTarget = LCase(Replace(targetDir, "/", "\"))
    Set wmi = GetObject("winmgmts:\\.\root\cimv2")
    If Err.Number <> 0 Or (wmi Is Nothing) Then
        Err.Clear
        On Error GoTo 0
        Exit Function
    End If

    Set procs = wmi.ExecQuery("SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name = 'python.exe' OR Name = 'pythonw.exe'")
    If Err.Number <> 0 Or (procs Is Nothing) Then
        Err.Clear
        On Error GoTo 0
        Exit Function
    End If

    For Each proc In procs
        cmd = ""
        If Not IsNull(proc.CommandLine) Then
            cmd = LCase(Replace(CStr(proc.CommandLine), "/", "\"))
        End If
        If InStr(cmd, normTarget) > 0 And InStr(cmd, "bot.py") > 0 Then
            IsBotRunning = True
            Exit For
        End If
    Next
    On Error GoTo 0
End Function

Sub RunDetachedWithVerify(fsoObj, shObj, logFolder, logPath, targetDir, command)
    On Error Resume Next
    shObj.Run command, SW_HIDE, False
    If Err.Number <> 0 Then
        WriteLog fsoObj, logFolder, logPath, "ERROR", "Initial spawn failed (" & Err.Number & ": " & Err.Description & ") for " & command
        Err.Clear
        On Error GoTo 0
        WScript.Quit 1
    End If
    On Error GoTo 0

    WriteLog fsoObj, logFolder, logPath, "INFO", "Spawned Antigravity Telegram Bot (detached): " & command

    ' Verify process survived initial startup window (1.5s)
    WScript.Sleep 1500
    If Not IsBotRunning(targetDir) Then
        WriteLog fsoObj, logFolder, logPath, "WARN", "Bot process exited immediately after spawn; retrying once in 2s..."
        WScript.Sleep 2000
        If Not IsBotRunning(targetDir) Then
            On Error Resume Next
            shObj.Run command, SW_HIDE, False
            If Err.Number = 0 Then
                WriteLog fsoObj, logFolder, logPath, "INFO", "Retry spawn dispatched: " & command
            Else
                WriteLog fsoObj, logFolder, logPath, "ERROR", "Retry spawn failed (" & Err.Number & ": " & Err.Description & ")"
                Err.Clear
            End If
            On Error GoTo 0
        End If
    End If
End Sub

Sub RunSupervised(fsoObj, shObj, logFolder, logPath, targetDir, command)
    Dim rapidCrashes, startTick, elapsedSec, rc
    rapidCrashes = 0
    WriteLog fsoObj, logFolder, logPath, "INFO", "Starting supervised loop: " & command

    Do
        If IsBotRunning(targetDir) Then
            WScript.Sleep 5000
        Else
            startTick = Timer
            On Error Resume Next
            rc = shObj.Run(command, SW_HIDE, True)
            If Err.Number <> 0 Then
                WriteLog fsoObj, logFolder, logPath, "ERROR", "Supervised spawn error (" & Err.Number & ": " & Err.Description & ")"
                Err.Clear
                rc = 1
            End If
            On Error GoTo 0

            If rc = 0 Then
                WriteLog fsoObj, logFolder, logPath, "INFO", "Bot exited cleanly (code 0); stopping supervisor."
                Exit Do
            End If

            elapsedSec = Timer - startTick
            If elapsedSec < 0 Then elapsedSec = elapsedSec + 86400
            If elapsedSec < 10 Then
                rapidCrashes = rapidCrashes + 1
            Else
                rapidCrashes = 0
            End If

            WriteLog fsoObj, logFolder, logPath, "WARN", "Bot exited with code " & rc & " after " & Round(elapsedSec, 1) & "s (rapidCrashes=" & rapidCrashes & ")."
            If rapidCrashes >= MAX_RAPID_CRASHES Then
                WriteLog fsoObj, logFolder, logPath, "ERROR", "Max rapid crashes (" & MAX_RAPID_CRASHES & ") reached; backing off for 60s."
                WScript.Sleep 60000
                rapidCrashes = 0
            Else
                WScript.Sleep 5000
            End If
        End If
    Loop
End Sub

Sub WriteLog(fsoObj, logFolder, logPath, level, message)
    On Error Resume Next
    If Not fsoObj.FolderExists(logFolder) Then
        fsoObj.CreateFolder(logFolder)
    End If
    Dim ts, line, stream
    ts = Year(Now) & "-" & TwoDigits(Month(Now)) & "-" & TwoDigits(Day(Now)) & " " & _
         TwoDigits(Hour(Now)) & ":" & TwoDigits(Minute(Now)) & ":" & TwoDigits(Second(Now))
    line = "[" & ts & "] [" & level & "] " & message
    Set stream = fsoObj.OpenTextFile(logPath, FOR_APPENDING, True)
    If Err.Number = 0 And Not (stream Is Nothing) Then
        stream.WriteLine line
        stream.Close
    End If
    Err.Clear
    On Error GoTo 0
End Sub

Function TwoDigits(n)
    If n < 10 Then
        TwoDigits = "0" & CStr(n)
    Else
        TwoDigits = CStr(n)
    End If
End Function
