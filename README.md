# claude-desktop-rpm

A script that verifies Anthropic's official Claude Desktop `.deb` package and converts it to a Fedora RPM.
This is not an official Anthropic project. The repo does not contain Claude itself; the package is downloaded from Anthropic's repository.

## Install

No need to clone the repo. Paste this into a terminal:

```bash
curl -fsSL https://claude.frondev.com | bash
```

It installs any missing packages, then builds and installs Claude Desktop.
It asks for your `sudo` password when needed. Do not run the command itself with `sudo`.

The address serves [`claude-rpm.sh`](claude-rpm.sh) from this repo. Opened in a browser, it redirects to this page.

## Update

Run the same command again. It does nothing if the installed version is current.

## Options

| Command | What it does |
|---|---|
| `curl -fsSL https://claude.frondev.com \| bash` | Builds and installs if there is a new version |
| `curl -fsSL https://claude.frondev.com \| bash -s -- --build` | Builds the RPM if there is a new version, without installing it |
| `curl -fsSL https://claude.frondev.com \| FORCE=1 bash` | Rebuilds and reinstalls even if the version is current |

Downloaded and built files are kept in `~/.cache/claude-rpm`.

## Verification

The `Release.gpg` signature is checked against a pinned key (`31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`),
then the `Release` → `Packages` → `.deb` chain is verified with SHA256. The resulting RPM is unsigned, so it is
installed with `--nogpgcheck` while all other repositories are disabled.

## Limitations

- x86_64 only. Tested on Fedora 45.
- The app does not update itself on Linux; run the script again to update.

## Uninstall

```bash
sudo dnf remove claude-desktop
rm -r ~/.cache/claude-rpm
```

## Hosting

`claude.frondev.com` is published from this repo with Hostainer; every push to `main` updates the address.
`Caddyfile` and `Staticfile` exist only for that.

## Hosting

Run `npm ci && npm run build` and publish only `dist` with Hostainer's static
runtime and SPA fallback disabled. The index file is a byte-for-byte copy
of the shell script. The agent must support `hostainer.static.json` so the
response is plain text and requests accepting HTML redirect to GitHub.
The Caddyfile is retained for standalone hosting.
