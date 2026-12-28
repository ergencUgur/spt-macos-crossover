# macOS'te CrossOver ile SPT 5.x

[English](README.md) | **Türkçe**

[SPT](https://github.com/SP-Tushonka) (Single Player Tarkov) 5.x'i Mac'te çalıştıran tek bir betik. Sunucu doğrudan macOS'te, launcher ve oyun CrossOver'da çalışır.

Bu, resmi olmayan bir topluluk çözümüdür. İçinde oyun dosyası veya SPT dosyası yoktur. Kendi Escape from Tarkov kopyanız olmalıdır.

## Denendiği sistem

| | |
|---|---|
| Mac | MacBook Pro, M4, 16 GB RAM |
| macOS | 27.2.1 |
| CrossOver | 26.3, D3DMetal grafik |
| SPT | 5.0.0 ve 5.0.1 |

Yani tek bir bilgisayar. Diğer Apple Silicon Mac'lerde de aynı düzeltmelerin gerekmesi beklenir. Intel Mac'ler, Fika ve diğer Wine uygulamaları denenmedi. Sonucunuzu Issues bölümüne yazabilirsiniz.

## Başlamadan önce

- SPT 5.x, SPT'nin kendi talimatlarıyla bir CrossOver şişesinin içindeki bir klasöre kurulmuş olmalı
- O şişede Windows x64 için .NET 10 runtime kurulu olmalı (SPT'nin ihtiyacı var)
- Şişenin grafik ayarında D3DMetal seçili olmalı
- Apple Silicon Mac'lerde Rosetta: `softwareupdate --install-rosetta`
- İlk çalıştırma için internet bağlantısı

## Kullanım

1. Oyunu, launcher'ı ve sunucuyu kapatın.
2. Bu depoyu indirin (**Code > Download ZIP**), zip'i açın ve o klasörde Terminal açın.
3. Düzeltmeleri uygulayın:

   ```bash
   bash spt-mac.sh setup
   ```

4. Şişedeki tüm uygulamalardan çıkın.
5. Sunucuyu başlatın, penceresini açık tutun:

   ```bash
   bash spt-mac.sh server
   ```

6. CrossOver'da `SPT.Launcher`'ı açın. `SPT.Server`'ı açmayın; o Windows sunucusudur ve orada çalışmaz.

Oyunun ilk açılışında ekran birkaç dakika boş kalabilir.

Betik SPT klasörünü kendisi bulur. Bulamazsa veya birden fazla kurulumunuz varsa:

```bash
bash spt-mac.sh setup --spt-dir "/SPT/klasörünün/yolu" --bottle "ŞişeAdı"
```

Buradaki SPT klasörü, içinde `EscapeFromTarkov.exe` ve `SPT_Runtime` bulunan klasördür.

## Her SPT güncellemesinden sonra

Güncelleme orijinal launcher'ı geri koyar, bu yüzden `setup` komutunu yeniden çalıştırın.

Güncellemeyi elle kopyalıyorsanız klasörleri birleştirin. Finder'daki **Değiştir** seçeneği önce eski klasörü kaldırır; modlarınız ve profilleriniz de gider. `ditto` ise birleştirir:

```bash
ditto "/yeni/SPT/paketinin/yolu" "/SPT/klasörünüzün/yolu"
```

Önce `SPT_Runtime/user` (profiller) ve `BepInEx` (modlar ve ayarları) klasörlerini yedekleyin.

## Neyi değiştiriyor?

| Sorun | Sebep | Çözüm |
|---|---|---|
| Sunucu `Hosting failed to start` / `Success.` diyerek kapanıyor | Wine, bellekteki anahtarı HTTPS sertifikasına ekleyemiyor (`CopyWithEphemeralKey`) | Windows sunucusu yerine `SPT.Server.Linux.dll`'i macOS'te x64 .NET ile çalıştırmak |
| `Unable to load shared library 'argon2_sharp_core'` | SPT bu kütüphanenin macOS sürümünü içermiyor | Resmi `Argon2Sharp` NuGet paketinden, SPT'nin kullandığı sürümle aynı `libargon2_sharp_core.dylib` dosyasını eklemek |
| Launcher hiç pencere açmadan kapanıyor | "Zaten açık mıyım?" kontrolü Wine'da yanlışlıkla evet diyor | Launcher'ı, bu kontrole 3 saniye bekleme verip kaynağından derlemek |
| `The version.dll in the game folder is not the SPT loader` (5.0.1) | Wine, oyun klasöründeki dosya yerine kendi `version.dll`'inin bilgisini veriyor | Launcher'ın bu cevabı kabul etmesi; gerçek dosyayı betik kontrol ediyor |
| `The required BattlEye service is not running` | Wine kendi `winhttp.dll` ve `version.dll` dosyalarını yüklüyor, SPT oyuna hiç yüklenmiyor | İkisini yalnızca `EscapeFromTarkov.exe` için `native,builtin` yapmak |
| Mod ayar menüsünde yazı yok | Şişede Arial eksik | Arial'ı kendi macOS'inizden kopyalamak |

Betik hiçbir şey silmez. Yaptıkları:

- `SPT.Launcher.exe`'yi değiştirir, ilkini `SPT.Launcher.original-<sürüm>.exe` adıyla saklar
- `SPT_Runtime` klasörüne `libargon2_sharp_core.dylib` ekler
- Şişeye iki kayıt defteri değeri ve dört yazı tipi dosyası ekler
- .NET 10'u `~/.dotnet-sdk10` ve `~/.dotnet-x64` klasörlerine, diğer .NET kurulumlarınızdan ayrı kurar

Launcher'ın kaynağı bir düzeltme artık uymayacak kadar değişirse veya derleme başarısız olursa betik durur ve launcher'ınıza dokunmaz.

<details>
<summary>Launcher neden kendini zaten açık sanıyor?</summary>

.NET açılırken Windows'un desteğini ölçmek için kendi iş parçacığına özel bir APC (user-mode APC) gönderir. Wine'da bu APC, iş parçacığının uyarılabilir ilk beklemesine kadar askıda kalır. Launcher'da bu bekleme `mutex.WaitOne(0)` satırıdır. Bekleme `WAIT_IO_COMPLETION` ile erken döner; süre 0 olduğu için .NET yeniden denemek yerine zaman aşımı bildirir. Launcher bunu "mutex başka bir kopyada" diye yorumlayıp kapanır. Süre sıfırdan büyük olunca .NET yeniden dener ve mutex'i alır.

Bu açıklama .NET ile launcher'ın kaynak koduna ve bir CrossOver loguna dayanıyor.

</details>

## Çalışmazsa

- **`DURDU` veya `UYARI`:** Terminal çıktısıyla bir issue açın.
- **Launcher açılıyor ama oyun başlamıyor:** `SPT_Runtime/user/logs/Launcher.log` dosyasının sonuna bakın.
- **Oyun açılıyor ama modlar yüklenmiyor:** `BepInEx/LogOutput.log` dosyasına bakın. Dosya yoksa SPT oyuna yüklenmemiştir; `setup`'ı yeniden çalıştırın ve 4. adımı atlamadığınızdan emin olun.
- **Launcher'ı geri almak için:** `SPT.Launcher.original-<sürüm>.exe` dosyasını `SPT.Launcher.exe`'nin üzerine kopyalayın.

Loglardaki dosya yollarında macOS kullanıcı adınız geçer. Paylaşmadan önce silin.

Bu kurulumla ilgili sorunları lütfen SPT ekibine götürmeyin. Bunu desteklemiyorlar ve buradaki launcher değiştirilmiş bir sürüm.

## Notlar

- Yalnızca SPT'nin çevrimdışı oyunu içindir. Canlı, çevrimiçi oyunu Mac'te çalıştırmaz ve BattlEye'a hiçbir şey yapmaz.
- SPT, Battlestate Games veya CodeWeavers ile bağlantısı yoktur.
- Launcher, kendi NCSA lisansı olan [SPT kaynağından](https://github.com/SP-Tushonka/launcher) sizin Mac'inizde derlenir. Bu depodaki dosyalar [MIT Lisansı](LICENSE) altındadır.
