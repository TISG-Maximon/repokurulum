' repokurulum
Set sh = CreateObject("WScript.Shell")
Set fs = CreateObject("Scripting.FileSystemObject")
ps1 = sh.ExpandEnvironmentStrings("%USERPROFILE%") & "\.claude\repokurulum-oturum.ps1"
If Not fs.FileExists(ps1) Then WScript.Quit 0
sh.Run "powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & ps1 & """ -Baslangic", 0, False
