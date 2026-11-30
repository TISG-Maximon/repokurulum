' repokurulum
Set sh = CreateObject("WScript.Shell")
Set fs = CreateObject("Scripting.FileSystemObject")
exe = sh.ExpandEnvironmentStrings("%USERPROFILE%") & "\.local\bin\notebooklm.exe"
If Not fs.FileExists(exe) Then WScript.Quit 0
logdir = sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\RepoKurulum\logs"
If Not fs.FolderExists(sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\RepoKurulum") Then fs.CreateFolder sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\RepoKurulum"
If Not fs.FolderExists(logdir) Then fs.CreateFolder logdir
sh.Environment("Process")("NOTEBOOKLM_HEADLESS_REAUTH") = "1"
sh.Environment("Process")("PYTHONUTF8") = "1"
sh.Environment("Process")("NO_COLOR") = "1"
kod = sh.Run("cmd /c """"" & exe & """ auth refresh --quiet --allow-headless >> """ & logdir & "\notebooklm-tazele.log"" 2>&1""", 0, True)
Set f = fs.OpenTextFile(logdir & "\notebooklm-tazele.log", 8, True)
f.WriteLine Now & " auth refresh cikis kodu: " & kod
f.Close
