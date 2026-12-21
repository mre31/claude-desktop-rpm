# claude-desktop-rpm

Anthropic'in resmî Claude Desktop `.deb` paketini doğrulayıp Fedora RPM'ine çeviren betik.
Resmî bir Anthropic projesi değildir. Bu repo Claude'un kendisini içermez, paket Anthropic'in deposundan indirilir.

## Kurulum

```bash
sudo dnf install rpm-build binutils gnupg2
gh repo clone mre31/claude-desktop-rpm
cd claude-desktop-rpm
./claude-rpm.sh --install
```

## Kullanım

| Komut | Ne yapar |
|---|---|
| `./claude-rpm.sh` | Yeni sürüm varsa RPM üretir, kurmaz |
| `./claude-rpm.sh --install` | Yeni sürüm varsa üretir ve kurar; güncellemek için de bu |
| `FORCE=1 ./claude-rpm.sh` | Sürüm güncel olsa da yeniden üretir |

İndirilen ve üretilen dosyalar `~/.cache/claude-rpm` altında durur.

## Doğrulama

`Release.gpg` imzası sabitlenmiş anahtarla (`31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`) kontrol edilir,
ardından `Release` → `Packages` → `.deb` zinciri SHA256 ile doğrulanır. Üretilen RPM imzasız olduğu için
`--nogpgcheck` ile, diğer depolar kapalıyken kurulur.

## Kısıtlar

- Yalnızca x86_64. Fedora 45'te denendi.
- Uygulama Linux'ta kendini güncellemez; betiği tekrar çalıştırmak gerekir.

## Kaldırma

```bash
sudo dnf remove claude-desktop
```
