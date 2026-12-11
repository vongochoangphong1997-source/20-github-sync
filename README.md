# github-sync

Scripts dong bo tat ca repo GitHub cua toi voi `D:\Project` (Windows, PowerShell 5.1+, can `git` va `gh` da dang nhap).

| File | Tac dung |
|---|---|
| `pull-all.bat` | **Lay xuong**: clone repo chua co, pull repo da co (chi fast-forward, bo qua repo co thay doi chua commit) |
| `push-all.bat` | **Day len**: kiem tra truoc (DryRun) -> hoi Y/N -> hoi commit message -> commit + push |
| `clone-all.ps1` | Clone repo chua co ve `D:\Project`. **Chu y:** repo nao ten khong bat dau bang so se bi **doi ten tren GitHub** thanh `NN-ten` (so tiep theo). |

Click dup file `.bat`, hoac chay truc tiep:

```powershell
.\pull-all.ps1 [-IncludeDirty]
.\push-all.ps1 [-Message "noi dung"] [-DryRun]
```

An toan cua `push-all`: khong force push; chan file nhay cam (`.env`, `*.key`, `*.pem`, `credentials*.json`...) va file > 100MB; chi dong vao repo cua tai khoan minh (repo nguoi khac nhu `n8n` duoc bo qua).
