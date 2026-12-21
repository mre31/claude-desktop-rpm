# claude-desktop-rpm

Anthropic'in resmî Claude Desktop `.deb` paketini doğrulayıp Fedora RPM'ine çeviren betik.
Resmî bir Anthropic projesi değildir. Bu repo Claude'un kendisini içermez, paket Anthropic'in deposundan indirilir.

## Kurulum

Repoyu klonlamaya gerek yok. Terminale yapıştır:

```bash
curl -fsSL --create-dirs -o ~/.local/bin/claude-rpm https://raw.githubusercontent.com/mre31/claude-desktop-rpm/main/claude-rpm.sh && bash ~/.local/bin/claude-rpm --install
```

Betiği `~/.local/bin/claude-rpm` olarak kaydeder, eksik paketleri kurar, ardından Claude Desktop'ı üretip yükler.
Kurulum adımlarında `sudo` şifreni sorar. Betiği `sudo` ile çalıştırma.

## Güncelleme

Aynı komutu tekrar çalıştır ya da:

```bash
bash ~/.local/bin/claude-rpm --install
```

Kurulu sürüm güncelse hiçbir şey yapmaz.

## Seçenekler

| Komut | Ne yapar |
|---|---|
| `bash ~/.local/bin/claude-rpm` | Yeni sürüm varsa RPM üretir, kurmaz |
| `bash ~/.local/bin/claude-rpm --install` | Yeni sürüm varsa üretir ve kurar |
| `FORCE=1 bash ~/.local/bin/claude-rpm` | Sürüm güncel olsa da yeniden üretir |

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
rm -r ~/.local/bin/claude-rpm ~/.cache/claude-rpm
```
