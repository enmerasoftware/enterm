<div align="center">

<img src="docs/media/icon.png" width="96" alt="Enterm simgesi">

# Enterm

**Tek görev, üç yapay zekâ ajanı, hakem sizin testleriniz. Kendi Mac'inizde.**

Claude Code, Codex, Gemini ve diğer resmi programları geldikleri gibi, yan yana çalıştıran yerel bir macOS tuvali.
Onları aynı görevde yarıştırın, kimin işi testlerinizden geçiyor görün, yaptıklarını yeniden izleyin, kimin kazandığını paylaşın.

[![Son sürüm](https://img.shields.io/github/v/release/enmerasoftware/enterm?label=release&color=d8ee4e&labelColor=14181a)](https://github.com/enmerasoftware/enterm/releases/latest)
[![Testler](https://img.shields.io/github/actions/workflow/status/enmerasoftware/enterm/ci.yml?branch=main&label=tests&labelColor=14181a)](https://github.com/enmerasoftware/enterm/actions/workflows/ci.yml)
[![macOS 14+ · Apple silicon](https://img.shields.io/badge/macOS-14%2B%20·%20Apple%20silicon-86d19a?labelColor=14181a)](#gereksinimler)
[![Swift](https://img.shields.io/badge/Swift-5.10-f47f78?labelColor=14181a)](Package.swift)
[![Lisans: MIT](https://img.shields.io/badge/license-MIT-7fa6ff?labelColor=14181a)](LICENSE)

[**İndir**](https://github.com/enmerasoftware/enterm/releases/latest) ·
[Belgeler](docs/README.md) ·
[Değişiklikler](CHANGELOG.md) ·
[Tartışmalar](https://github.com/enmerasoftware/enterm/discussions) ·
[English](README.md)

<img src="docs/media/hero.gif" alt="Aynı görevde yarışan iki ajan, ardından testlerle sonuç sayfası ve paylaşım kartı" width="800">

</div>

---

## İçindekiler

- [Bir bakışta](#bir-bakışta)
- [Neden Enterm](#neden-enterm)
- [Özellikler](#özellikler): [Yarış](#yarış) · [Zaman çizelgesi](#zaman-çizelgesi) · [Kütüphane](#kütüphane) · [Tasarım kontrolü](#tasarım-kontrolü) · [Tuval](#tuval-ve-projeler) · [MCP](#ajanlar-tuvali-yönetir-mcp) · [Yerleşik görünümler](#yerleşik-görünümler)
- [Desteklenen ajanlar](#desteklenen-ajanlar)
- [Nasıl çalışır](#nasıl-çalışır)
- [Karşılaştırma](#karşılaştırma)
- [Kurulum](#kurulum) · [Gereksinimler](#gereksinimler) · [Kaynaktan derleme](#kaynaktan-derleme)
- [Klavye kısayolları](#klavye-kısayolları)
- [Gizlilik ve güvenlik](#gizlilik-ve-güvenlik)
- [Diller](#diller)
- [Yol haritası](#yol-haritası) · [Katkı](#katkı) · [Teşekkürler](#teşekkürler) · [Lisans](#lisans)

## Bir bakışta

| | |
|---|---|
| **Ne** | Proje sekmelerinde gruplanan terminal kutularından oluşan, resmi ajan programlarını değiştirmeden çalıştıran bir tuval |
| **Ajanlar** | Claude Code, Codex, Gemini, Antigravity, opencode, GitHub Copilot, Cursor, Grok ya da kendi eklediğiniz bir program |
| **0.1.11'de yeni** | Yalnız izninizle anonim kullanım sayımı · Mac'teki gibi açılan, kilit ekranı yenilenmiş iPhone uygulaması · daha ferah, Mac'e bağlantısı daha sağlam iPhone uygulaması · yarış sonuçları, var olan testleri değiştiren ajanı işaretler · İçerik beceri paketi · ajan onayınızı beklerken yarış saati durur · yeniden başlatmadan sonra oturumlar kendi alanlarına döner · Claude Code'a verilen istem yeni kurulumda da başlar · [Kütüphane](#kütüphane) · [Tasarım kontrolü](#tasarım-kontrolü) |
| **Kurulumunuz** | `~/.zshrc`, `~/.claude`, `~/.codex` dosyalarına asla dokunmaz; abonelik token'larınızı asla görmez |
| **Oturumlar** | Arka plandaki bir serviste yaşar, uygulamayı kapattığınızda da çalışmaya devam eder |
| **Yük** | Yerel AppKit ve SwiftUI; boştayken hiçbir şey hareket etmez, hiçbir şey yoklama yapmaz |
| **Fiyat** | Ücretsiz ve açık kaynak, MIT |

## Neden Enterm

- **Satıcıdan bağımsız.** İşe hangi ajan uyuyorsa onu kullanın, ya da birkaçını birden. Hesap yok, abonelik yok, bağımlılık yok.
- **Resmi programlar, değiştirilmeden.** Enterm zaten kullandığınız programları başlatır; onları yamalamaz, araya girmez, yeniden yazmaz. Böylece kendi planınız ve ayarlarınızla çalışmaya devam ederler.
- **Oturumlar kapanışı atlatır.** Terminallerin sahibi arka plandaki bir servistir (`entermd`). Pencereyi kapatın, uygulamayı güncelleyin, iş sürer.
- **Sekme şeridi değil, tuval.** Her ajan ve terminal bir kutudur; döşeyin, taşıyın, boyutlandırın, gruplayın. Her proje sekmesi kendi görünümünü hatırlar.
- **Tasarımı gereği hafif.** Hareket yalnız bir şey olduğunda çalışır; düşük güç modunda ya da pencere gizliyken durur. Kullanmadığınız özellik yük bindirmez.

## Özellikler

### Yarış

<img src="docs/media/race.png" alt="Aynı görevde yarışan iki ajan, her biri kendi worktree'sinde" width="800">

Bir görevi birkaç ajana verin, en iyi sonucu alın.

1. Eylem menüsünden, komut paletinden ya da tuval menüsünden **Yarış Başlat**'ı seçin. Görevi yazın, Claude Code, Codex ve Gemini arasından iki ya da üçünü seçin, isterseniz bir test komutu da verin (`Package.swift`, `package.json`, `Cargo.toml`, `go.mod`, `pyproject.toml`, `Gemfile`, `Makefile` ve başkalarından bulunur).
2. Her yarışan aynı commit'ten açılan **kendi git worktree'sini** ve aynı talimatı alır; böylece yarış adil olur, ana klasörünüze dokunulmaz.
3. Yarışanlar **kendi sekmelerinde** yan yana açılır. Her kutunun canlı bir şeridi vardır: geçen süre, değişen dosyalar, eklenen ve silinen satırlar ve bayrağa doğru ilerleyen bir koşucu. **Madalyalar** bitiş sırasını işaretler.
4. **Sonuçlar sayfası** her yarışanı farkıyla birlikte listeler, testleri her yarışan için ayrı çalıştırır ve geçip geçmediğini gösterir.
5. **Kazanan Bu**, kazananın bıraktığı değişiklikleri commit'ler, dalını `--no-ff` ile birleştirir, diğer kutuları kapatır ve yarışın açtığı bütün worktree'leri ve dalları siler. **Yarışı Bırak** hiçbir şey birleştirmeden hepsini kaldırır.

**Sonucu Paylaş**, sonucu bir gönderiye yapıştırabileceğiniz bir karta ya da sitede kendi bağlantısı olan bir sayfaya çevirir; Mac'inizden yalnız görev, süreler, satır sayıları ve test sonuçları çıkar. Ayrıntılar: [docs/race.md](docs/race.md).

<img src="docs/media/race-results.png" alt="Testler ve Kazanan Bu ile yarış sonucu" width="800">

### Zaman çizelgesi

<img src="docs/media/timeline.png" alt="Bir yarışın zaman çizelgesi oynatımı" width="800">

Bir ajanın yaptıklarının, programın kendi dökümünden okunan hareketli bir tekrarı (Claude Code ve Codex); fazladan hiçbir şey kaydedilmez.

- Her ajanın bir şeridi vardır; **istekler, yanıtlar, düzenlemeler, komutlar ve okumalar** renkli işaretlerle görünür. Bir yarış bütün şeritlerini birlikte oynatır.
- Oynatma etkinlik akışını kaydırır ve dokunulan dosyaları yakar. Uzun beklemeler kısaltılır, böylece tekrar beklemeyi değil işi gösterir.
- **Hızlı, Normal, Yavaş** işin uzunluğu ne olursa olsun bütün tekrarın ne kadar süreceğini belirler. İleri geri sarmak için şeridin üzerinde sürükleyin.
- **HTML Olarak Kaydet** her tarayıcıda oynayan, kendi içinde tam tek bir dosya dışa aktarır. Dosya istekleri ve komutları içerir, paylaşmadan önce göz atın.

Bir kutunun menüsünden, ayrıntılar bölmesinden, komut paletinden ya da **Yarışı Tekrar İzle** ile açın. Ayrıntılar: [docs/timeline.md](docs/timeline.md).

### Kütüphane

[`library/`](library) klasöründeki incelenmiş istemler, yarış görevleri ve beceri paketleri; bir de topluluk rafı: uygulamadan paylaştığınız istem hemen herkesin Kütüphanesinde ve [enterm.enmeraapps.com/library](https://enterm.enmeraapps.com/library) sayfasında görünür. Arayın ve kaydedin; bir istemi **Çalıştır** ile tek tıkla yeni bir oturumda başlatın, **Yarıştır** ile ajanlara aynı anda verin, ya da bir beceri paketinin dosyalarına bakıp yeni Claude Code oturumlarına ekleyin. **İstem Paylaş** sizinkini otomatik denetimden sonra yayınlar; başkalarının paylaştıklarını beğenip bildirebilirsiniz. Hiçbir şey kendiliğinden çalışmaz: önce okursunuz. Ayrıntı: [docs/library.md](docs/library.md).

### Tasarım kontrolü

Öndeki projede [ai-design-check](https://github.com/enmerasoftware/ai-design-check): yapay zekâyla yapılmış bir arayüzü üretilmiş gösteren şeyler, dosyaya ve alana göre; web projeleri ile SwiftUI, Compose, Flutter ve React Native uygulamaları için. Mekanik düzeltmeleri önizleyip uygulayın, çalışan sayfayı tarayın, kalanını bir ajana düzelttirin ya da denetleyicinin kendisinin hangi ekranın temiz olduğuna karar verdiği bir **tasarım yarışı** başlatın. Ayrıntı: [docs/design-check.md](docs/design-check.md).

### Tuval ve projeler

- Oturumlar ve görünümler **kaydırılabilen bir tuvaldeki kutulardır**: döşeyin, serbestçe taşıyın, boyutlandırın, gruplayın, yerleşimleri kaydedin, geri alın. İşaretçinin çevresinde yakınlaştırmak için kıstırın ya da `⌘` ile kaydırın.
- **Proje sekmeleri** tuvali tek bir projeye süzer ve her biri kendi kaydırma ve yakınlaştırma durumunu hatırlar. **Tüm Alanlar** bütün kutuları gösterir. Başka projedeki oturum çalışmaya devam eder.
- İzin soruları kutuyu yakar ve tek bir **Onay Kutusu**'nda toplanır.
- Claude Code ve Codex için beş saatlik ve haftalık **kullanım sınırları** durum satırında.
- Ajanlara atanmış kartlardan oluşan bir **pano**: bir kartı *Sürüyor*'a taşımak onu ajanına gönderir, ajan da sonucu bildirir.
- Adı verilmemiş kutular programın kendi oturum başlığını gösterir; oturumun dinlediği **portlar** kutuda görünür.
- **Sohbet görünümü** (`⇧⌘M`) bir Claude Code ya da Codex oturumunu, dökümünden okunan bir konuşma olarak gösterir.
- whisper.cpp ile yerel **dikte**; yalnız siz dikte ederken çalışır.
- Ayarlar'dan açtığınız hazır **beceri paketleri** (yazılım, içerik, video, görsel), `~/.claude`'a yazmadan oturum başına yüklenir. Bkz. [`skills/`](skills/).
- **`enterm://` bağlantıları** bir klasörü bir program ve görevle, bir oturumu, bir ayar sayfasını ya da panoyu açar. Program başlatacak bir bağlantı önce sorar.

### Ajanlar tuvali yönetir (MCP)

Yerel bir MCP köprüsü ajanların tuvali kendilerinin yönetmesini sağlar: tuvalin durumunu okumak, kutu açmak (hemen ya da sıraya alarak), ekip kurmak, git worktree açmak, kendi açtıkları kutuları kapatmak, pano kartı eklemek ve taşımak, içerik göstermek ve düzenlemek. Bağlamı paylaşmak için iki kutu arasına çizgi çekin.

Güvenlik sınırları: kutu açan araçlar oturumun yetki kartında *Başka Ajana İş Verme* iznini ister; bir ajan yalnız kendi açtığı kutuları kapatabilir; bir kartı *Bitti*'ye yalnız siz taşıyabilirsiniz; başka bir ajanın mesajı asla sizin onayınız yerine geçmez. Tam başvuru: [docs/mcp.md](docs/mcp.md).

### Yerleşik görünümler

Terminallerin yanında tuvalde web tarayıcısı, web sayfaları, notlar, beyaz tahta, dosya gezgini, video ve iOS Simülatörü ile Android emülatörü kutuları bulunur (Android'de `adb` ile dokunma, kaydırma ve yazma). Ajanlar isterseniz site başına izinle bir Safari penceresi kullanabilir.

## Desteklenen ajanlar

Enterm her programı kendi komutuyla başlatır. Entegrasyon ayar dosyalarınızdan değil, başlatma argümanları ve ortam değişkenleriyle gelir.

| Program | Komut | Durum ve onaylar | Tuval araçları (MCP) | Sohbet görünümü ve zaman çizelgesi | Yarış |
|---|---|:-:|:-:|:-:|:-:|
| Claude Code | `claude` | ✓ `--settings` ile kancalar | ✓ `--mcp-config` | ✓ | ✓ |
| Codex | `codex` | ✓ `-c` ile kancalar ve `notify`¹ | ✓ `-c mcp_servers` | ✓ | ✓ |
| Gemini | `gemini` | ✓ sistem ayarları katmanı² | ✓ | | ✓ |
| opencode | `opencode` | ✓ `OPENCODE_CONFIG_DIR` ile eklenti | ✓ | | |
| GitHub Copilot | `copilot` | ✓ `--plugin-dir` | ✓ `--additional-mcp-config` | | |
| Cursor | `cursor-agent` | ✓ `--plugin-dir` | ✓ | | |
| Antigravity | `agy` | ✓ bir kerelik onaydan sonra | | | |
| Grok | `grok` | düz terminal olarak çalışır | | | |
| Kendi programınız | herhangi biri | düz terminal olarak çalışır | | | |

¹ Codex kancalara bir kez kendi `/hooks` ekranında güvenmenizi ister; o zamana kadar çalışmazlar.
² Yalnız Mac'te Gemini için yönetici sistem ayarları dosyası yoksa; varsa o dosya geçerli kalır.

## Nasıl çalışır

```mermaid
flowchart LR
    subgraph Mac
        App["Enterm.app<br/>tuval, sayfalar"] <-->|Unix soketi| D["entermd<br/>terminallerin sahibi"]
        D --> P1["claude"] & P2["codex"] & P3["…"]
        P1 & P2 & P3 -->|kancalar, MCP| CLI["enterm CLI<br/>kancalar + MCP köprüsü"]
        CLI -->|olaylar| D
    end
```

Uygulama yalnızca bir görünümdür: kapatmak `entermd`'yi ve bütün oturumları çalışır halde bırakır, bir sonraki açılış onları kaldığı yerden alır. `enterm` komutu ajanların çağırdığı şeydir: kancaları durumu ve izin isteklerini bildirir, MCP kipi de onlara tuval araçlarını verir. Daha fazlası: [docs/architecture.md](docs/architecture.md).

## Karşılaştırma

Enterm bir terminal ile bir IDE arasında, birden çok ajan çalıştıran ve sayısı artan masaüstü uygulamalarının yanında durur. Nereye oturduğunun kaba bir haritası:

| | Düz terminal ya da tmux | IDE ajan paneli | Bulutta ajan çalıştırıcı | Diğer ajan masaüstü uygulamaları¹ | **Enterm** |
|---|:-:|:-:|:-:|:-:|:-:|
| Üreticilerin resmi programlarını değiştirmeden çalıştırır | ✓ | değişir | | çoğu | ✓ |
| Birden çok üretici yan yana | ✓ | değişir | değişir | ✓ | ✓ |
| Uygulamadan çıkınca oturumlar çalışmayı sürdürür | tmux | | ✓ | bazıları | ✓ |
| Hangi ajanın sizi beklediğini görür, onayları toplar | | ✓ | ✓ | çoğu | ✓ |
| Aynı görevi birkaç ajana verip karşılaştırma ve birleştirme | | | bazıları | bazıları | ✓ |
| Her yarışçıda test komutunuzu çalıştırır, geçti ya da kaldı gösterir | | | | bulunamadı | ✓ |
| Bir ajanın yaptıklarının hareketli tekrarı | | | | bulunamadı | ✓ |
| Kart ya da sayfa olarak paylaşılabilen sonuç | | | | bulunamadı | ✓ |
| Yerel Mac uygulaması (Swift; Electron ya da web görünümü yok) | ✓ | değişir | | birkaçı | ✓ |
| Kod Mac'inizde kalır | ✓ | ✓ | | ✓ | ✓ |

¹ Aralık 2026'da Parallel Code, Poracode, Pragma, omux, open-maestri, CodeGrid, Conductor, Nimbalyst ve Claude Squad'ın herkese açık belgelerinden okundu. Birkaçı aynı görevi birkaç ajana verip en iyisini birleştirebiliyor; sonuçları sıraladıkları yerde bunu süreye göre, elle ya da bir yapay zekâ hakemiyle yapıyorlar. Güncelliğini yitirmiş bir satır görürseniz [bir issue açın](https://github.com/enmerasoftware/enterm/issues), düzeltilir.

## Kurulum

**DMG.** Son sürümü [GitHub Releases](https://github.com/enmerasoftware/enterm/releases/latest) sayfasından indirin, DMG'yi açın ve Enterm'i Uygulamalar klasörüne sürükleyin. Sürümler Developer ID ile imzalı ve Apple onaylıdır (notarization), Sparkle ile kendilerini günceller.

**Homebrew.**

```bash
brew tap enmerasoftware/tap
brew trust enmerasoftware/tap   # Homebrew yeni bir depodan cask yüklemeden önce onay ister
brew install --cask enterm
```

Ardından kullanmak istediğiniz ajanları (örneğin Claude Code ya da Codex) üreticilerinin anlattığı şekilde kurun. Enterm onları oturum açma kabuğunuz üzerinden bulur; biri eksikse resmi kurulum komutunu gösterir ve görebileceğiniz bir terminalde çalıştırır.

### Gereksinimler

- Apple silicon üzerinde macOS 14 (Sonoma) ya da üstü. Sürüm derlemeleri yalnız arm64'tür.
- Üreticisinin anlattığı şekilde kurulmuş ve oturum açılmış en az bir ajan programı. Düz terminal başka hiçbir şey gerektirmez.
- İsteğe bağlı: yarışlar ve worktree'ler için `git`; iOS Simülatörü kutuları için Xcode; Android kutuları için `adb`.

### Kaynaktan derleme

`/Applications/Xcode.app` konumunda Xcode kurulu olmalı.

```bash
git clone https://github.com/enmerasoftware/enterm.git && cd enterm
scripts/bundle.sh release
open build/release-$(git rev-parse --short HEAD)/Enterm.app
```

Testler:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

`DEVELOPER_DIR`, Swift'i derlemenin ihtiyaç duyduğu tam Xcode araç zincirine yönlendirir; `xcode-select` Komut Satırı Araçları'nı gösterse bile bu gereklidir. Depo yapısı, test sürücüsü ve sürüm yayınlama süreci [CONTRIBUTING.md](CONTRIBUTING.md) ve [docs/MAINTAINERS.md](docs/MAINTAINERS.md) içinde.

## Klavye kısayolları

Her kısayolu **Ayarlar → Kısayollar**'dan değiştirebilirsiniz; her komut paletin içindedir (`⌘K`).

| Eylem | Tuşlar | Eylem | Tuşlar |
|---|---|---|---|
| Komut paleti | `⌘K` | Yeni terminal | `⌘T` |
| Yeni oturum | `⌘N` | Yeni proje | `⇧⌘N` |
| Kutuyu kapat | `⌘W` | Son kapatılanı yeniden aç | `⇧⌘T` |
| Kutuyu büyüt / tümünü gör | `⌘↩` | Ayrıntılar | `⌘I` |
| Durdur | `⌘.` | Sonraki / önceki oturum | `⌘]` / `⌘[` |
| Sohbet görünümü | `⇧⌘M` | Onay kutusu | `⇧⌘O` |
| Pano | `⇧⌘B` | Değişiklikler | `⇧⌘G` |
| Dosyalar | `⇧⌘E` | Tarayıcı | `⇧⌘D` |
| Odak modu | `⇧⌘F` | Durak hattı | `⇧⌘L` |
| Yakınlaştır / uzaklaştır | `⌘=` / `⌘-` | Sığdır | `⌥⌘0` |
| Kutuyu bir yarıya yerleştir | `⌃⌥` + ok | Yandaki kutuya geç | `⌥⌘` + ok |
| Düzeni geri al / yinele | `⌥⌘Z` / `⌥⇧⌘Z` | Ayarlar | `⌘,` |
| Konuşarak yaz | `⌃⌘` basılı tutun | | |

## Gizlilik ve güvenlik

- **Ayar dosyası değişmez.** Enterm `~/.zshrc`, `~/.claude`, `~/.codex` ya da size ait başka bir ayar dosyasına asla yazmaz. Kanca ve eklenti dosyaları kendi destek klasöründe durur.
- **Token yok.** Abonelik token'larınız resmi programın içinde kalır, Enterm'e hiç gelmez. İkinci bir hesap `CLAUDE_CONFIG_DIR` ya da `CODEX_HOME` ile programın kendisinde durur.
- **İzniniz olmadan sayım yok.** Enterm kullanımı saymak için bir kez sorar. İzin verirseniz günde en çok bir kez sürümünü, açıldığını ve hangi bölümlerin kullanıldığını gönderir: [kimlik, komut ya da dosya adı göndermez](docs/faq.md#what-data-leaves-my-mac-is-there-telemetry). Bunun dışında yalnız gördüğünüz işler için internete çıkar: güncelleme denetimi, istediğinizde dikte modeli ya da bir ajanın resmi kurulumu, açtığınız web sayfaları ve paylaşmayı seçtiğiniz yarış sonuçları. Ajanlar kendi üreticileriyle düz terminalde olduğu gibi konuşur.
- **Görünen izinler.** Varsayılan olarak her program kendi sorularını düz terminaldeki gibi sorar. Daha sıkı şablonlarda (Salt Okuma, Geliştirme, Yönetici, Sunucu Bakımı) kararı Enterm'in yetki kartı verir ve her karar kayda geçer.
- **İmzalı güncellemeler.** Developer ID imzası, Apple onayı (notarization) ve EdDSA anahtarıyla imzalı Sparkle güncellemeleri.

Güvenlik açıklarını lütfen gizli bildirin: bkz. [SECURITY.md](SECURITY.md).

## Diller

Enterm **İngilizce ve Türkçe** kullanılabilir; sistem dilini ya da Ayarlar'daki seçimi izler.

Kod Türkçe yazılır, İngilizce ise Türkçe kaynak metinle anahtarlanmış bir tablodur: [`Resources/en.json`](Resources/en.json). Kurulan metinde parçalar için `%@` kullanılır (`"Ekip %@"` → `"Team %@"`). `scripts/strings.py` İngilizcesi olmayan her ekran metnini listeler, CI da aynı denetimi yapar. Üçüncü bir dil eklemek yeni bir tablo ve paketleme adımında küçük bir değişiklik demektir; lütfen önce bir issue açın. Ayrıntılar: [CONTRIBUTING.md](CONTRIBUTING.md#text-on-screen).

## Yol haritası

Planlananlar, belirli bir sırası olmadan. Fikirlerinizi ve oylarınızı [Tartışmalar](https://github.com/enmerasoftware/enterm/discussions)'da bekliyoruz.

- Dökümleri ve başlatma seçenekleri izin verdikçe daha fazla program için yarış ve zaman çizelgesi.
- Katkıda bulunanların yardımıyla daha fazla dil.
- Daha fazla hazır beceri paketi.

## Katkı

Issue ve pull request'ler İngilizce ya da Türkçe açılabilir. İlk katkı için en kolayı yeni bir beceri paketidir. [CONTRIBUTING.md](CONTRIBUTING.md) ile başlayın; sorular [Tartışmalar](https://github.com/enmerasoftware/enterm/discussions)'a, yardım istekleri [SUPPORT.md](SUPPORT.md)'ye. Bu proje bir [Davranış Kuralları](CODE_OF_CONDUCT.md) metnini izler.

## Teşekkürler

Enterm terminal öykünmesi için [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm), güncellemeler için [Sparkle](https://sparkle-project.org) ve yerel dikte için [whisper.cpp](https://github.com/ggerganov/whisper.cpp) üzerine kuruludur. Claude Code, Codex, Gemini ve diğer programlar üreticilerine aittir; Enterm'in onlarla bir bağı yoktur.

## Lisans

MIT, bkz. [LICENSE](LICENSE). [Enmera](https://github.com/enmerasoftware) tarafından yapıldı.
