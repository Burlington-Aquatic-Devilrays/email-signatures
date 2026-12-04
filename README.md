# Email signatures

Gmail signatures for Burlington Aquatic Devilrays Google Workspace accounts, pushed with [GAM7](https://github.com/GAM-team/GAM).

The images in `assets/` are served by GitHub Pages at
`https://burlington-aquatic-devilrays.github.io/email-signatures/assets/`, and every signature sent links to them.
**Do not rename, move or delete files in `assets/`**, or the images break in emails already sent.
To change an image, add a new file and point `signature-config.json` at it.

## Files

| File | What it is |
| --- | --- |
| `signature-template.html` | The signature layout, with `{{Placeholders}}` |
| `signature-config.json` | Club-wide details: name, website, colour, logo, social links, `AssetBaseUrl` |
| `users.csv` | One row per account: Email, Name, Title, Volunteer (yes/no; no drops "(Volunteer)" after the title), Phone, Skip. Not in git (personal data) |
| `Update-UserList.ps1` | Creates or refreshes `users.csv` from Google Workspace, keeping your edits |
| `Deploy-Signatures.ps1` | Builds every signature; pushes them to Gmail with `-Apply` |
| `Make-Logo.ps1` / `Make-Icons.ps1` | Rebuild the ray logo and the social icons in `assets/` |

## Use

Run these in PowerShell, from this folder, on a PC where GAM is set up.

```powershell
powershell -ExecutionPolicy Bypass -File .\Update-UserList.ps1      # then edit titles in users.csv
powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1    # preview only: out\preview.html
powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1 -Apply -Only someone@burlingtondevilrays.ca
powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1 -Apply   # everyone not marked Skip
```

Users can still edit their own signature in Gmail; re-running `-Apply` puts the standard one back.
