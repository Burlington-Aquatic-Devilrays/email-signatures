# Email signatures

Gmail signatures for Burlington Aquatic Devilrays Google Workspace accounts, pushed with [GAM7](https://github.com/GAM-team/GAM).

The images in `assets/` are served by GitHub Pages at
`https://burlington-aquatic-devilrays.github.io/email-signatures/assets/`, and every signature sent links to them.
**Do not rename, move or delete files in `assets/`**, or the images break in emails already sent.
To change an image, add a new file and point `signature-config.json` at it.

## How it runs

A GitHub Actions workflow (`.github/workflows/deploy-signatures.yml`) pushes every signature:

- every hour, which picks up roster changes and undoes signatures people edited by hand;
- whenever the template, config or script changes on `main`;
- on demand: **Actions > Deploy email signatures > Run workflow** (optionally for a few addresses only).

The **roster** is the first tab of the *Email Signature Roster* Google Sheet in the *BAD Board - Restricted*
shared drive, with the columns
`Email, Name, Title, Volunteer, Phone, Skip`:

- **Volunteer:** `no` drops "(Volunteer)" after the title.
- **Skip:** `yes` leaves that account's signature alone.

Editing the sheet is how titles and names change; the next hourly run applies it.

Signing in to Google is keyless: the workflow proves to Google Cloud that it is this repo's `main` branch
(Workload Identity Federation), then acts as the `signature-bot` service account. That account may only
change Gmail signature settings (`gmail.settings.basic`). No key or password is stored in GitHub.
One-time setup is in `setup/cloud-shell-setup.sh`.

GitHub turns off hourly runs in a public repo after 60 days with no commits; it emails the repo admins
first, and one click under **Actions** turns them back on.

## Files

| File | What it is |
| --- | --- |
| `signature-template.html` | The signature layout, with `{{Placeholders}}` |
| `signature-config.json` | Club-wide details: name, website, colour, logo, social links, `AssetBaseUrl` |
| `Deploy-Signatures.ps1` | Builds every signature; pushes them to Gmail with `-Apply` |
| `.github/workflows/deploy-signatures.yml` | Runs the script in GitHub Actions |
| `setup/cloud-shell-setup.sh` | One-time Google Cloud setup for the keyless sign-in |
| `Update-UserList.ps1` | Local only: builds a `users.csv` from Google Workspace (handy for adding new accounts) |
| `Make-Logo.ps1` / `Make-Icons.ps1` | Rebuild the ray logo and the social icons in `assets/` |

## Running it by hand (optional)

On a PC with GAM set up, the script uses a local `users.csv` instead of the sheet.
`users.csv` holds personal data, so it is git-ignored.

```powershell
powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1    # preview only: out\preview.html
powershell -ExecutionPolicy Bypass -File .\Deploy-Signatures.ps1 -Apply -Only someone@burlingtondevilrays.ca
```
