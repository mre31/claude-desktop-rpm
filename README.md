# claude-desktop-rpm

Anthropic'in resmî Claude Desktop `.deb` paketini doğrulayıp Fedora RPM'ine çeviren betik.
Resmî bir Anthropic projesi değildir. Bu repo Claude'un kendisini içermez, paket Anthropic'in deposundan indirilir.

## Kurulum

Repoyu klonlamaya gerek yok. Terminale yapıştır:

```bash
curl -fsSL https://claude.frondev.com | bash
```

Eksik paketleri kurar, ardından Claude Desktop'ı üretip yükler.
Kurulum adımlarında `sudo` şifreni sorar. Komutu `sudo` ile çalıştırma.

Adres, bu repodaki [`claude-rpm.sh`](claude-rpm.sh) dosyasını verir. Tarayıcıda açılırsa bu sayfaya yönlendirir.

## Güncelleme

Aynı komutu tekrar çalıştır. Kurulu sürüm güncelse hiçbir şey yapmaz.

## Seçenekler

| Komut | Ne yapar |
|---|---|
| `curl -fsSL https://claude.frondev.com \| bash` | Yeni sürüm varsa üretir ve kurar |
| `curl -fsSL https://claude.frondev.com \| bash -s -- --build` | Yeni sürüm varsa RPM üretir, kurmaz |
| `curl -fsSL https://claude.frondev.com \| FORCE=1 bash` | Sürüm güncel olsa da yeniden üretir ve kurar |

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
rm -r ~/.cache/claude-rpm
```

## Barındırma

`claude.frondev.com` Hostainer üzerinde bu repodan yayınlanır; `main`'e gelen her push adresi günceller.
`Caddyfile` ve `Staticfile` yalnızca bunun içindir.
