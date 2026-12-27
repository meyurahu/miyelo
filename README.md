<div align="center">

<img src="assets/images/app_icon.png" alt="Miyelo Logo" width="110" />

# 🐾 Miyelo

**Kediler için sıcak yuvalar ve pati severler için güvenli bir sosyal buluşma alanı.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-F48FB1?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-B39DDB?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=3A2449)](https://firebase.google.com)
[![Cloudinary](https://img.shields.io/badge/Media-Cloudinary-3448C5?style=for-the-badge&logo=cloudinary&logoColor=white)](https://cloudinary.com)
[![Platform](https://img.shields.io/badge/Platform-Android-81C784?style=for-the-badge&logo=android&logoColor=white)](#)

*Türkiye'nin 81 ilinde güvenli sahiplendirme ilanları, yuva uyum puanlama sistemi, anlık mesajlaşma, sahiplendirme sonrası 7 / 30 / 90 gün takibi ve topluluk akışı bir arada.*

<br />

<img src="assets/images/miyelo_hero.png" alt="Miyelo Hero" width="600" />

</div>

---

## ✨ Hakkında

**Miyelo**, sahiplenilmeyi bekleyen kedilerle sorumluluk sahibi yeni ailelerini buluşturmayı amaçlayan, sıcak ve kullanıcı dostu tasarıma sahip bir **Flutter** mobil uygulamasıdır. Sıradan bir ilan platformunun ötesine geçerek **Yuva Uyum Testi ve Rozet Sistemi**, **kalıcı spam korumalı başvuru kilidi**, **birebir & başvuru sohbet ekranları**, **sahiplendirme sonrası 7 / 30 / 90 gün takip kontrolleri** ve **Pati Akışı** sosyal bölümüyle uçtan uca bir deneyim sunar.

---

## 📱 Ekran Görüntüleri

| İlanlar & Filtreleme | İlan Detay | Pati Akışı | Mesajlaşma |
| :---: | :---: | :---: | :---: |
| <img src="assets/screenshots/home.jpeg" width="190" alt="İlanlar Ekranı" /> | <img src="assets/screenshots/detail.jpeg" width="190" alt="İlan Detay" /> | <img src="assets/screenshots/feed.jpeg" width="190" alt="Pati Akışı" /> | <img src="assets/screenshots/chat.jpeg" width="190" alt="Sohbet Ekranı" /> |
| *81 il ve durum rozetleri* | *İlan bilgileri ve başvuru* | *Anı, beğeni ve yorumlar* | *Başvuru ve uyum rozeti* |

| Filtre Paneli | Başvurular | Takip Kontrolleri | Profil |
| :---: | :---: | :---: | :---: |
| <img src="assets/screenshots/filter.jpeg" width="190" alt="Filtre Paneli" /> | <img src="assets/screenshots/requests.jpeg" width="190" alt="Başvurular" /> | <img src="assets/screenshots/followup.jpeg" width="190" alt="Takip Kontrolleri" /> | <img src="assets/screenshots/profile.jpeg" width="190" alt="Profil Ekranı" /> |
| *İl, ilçe, yaş ve mizaç* | *Gelen/giden ve onay akışı* | *7 / 30 / 90 gün raporları* | *Gönderi, ilan ve rozet* |

---

## 🚀 Öne Çıkan Özellikler

### 🏡 Sahiplendirme İlanları ve Gelişmiş Filtreleme
- **81 İl ve İlçe Desteği:** Türkiye'deki tüm şehir ve ilçeleri kapsayan dinamik konum yapısı (`turkey_locations.dart`).
- **Çoklu Filtre Paneli:** Şehir, ilçe, cinsiyet, yaş aralığı (`0-3`, `4-6`, `7-12`, `12+ ay`) ve genişletilmiş mizaç etiketleriyle anlık süzme.
- **Aktif Filtre Rozeti:** Seçili filtre sayısını gösteren buton (`Filtrele (n)`) ve tek dokunuşla temizleme.
- **Kapak Fotoğrafı Seçimi:** İlan oluştururken birden fazla fotoğraf ekleme ve kapak görselini belirleme.

### 🛡️ Güvenli Başvuru, Uyum Rozeti, Mesajlaşma ve Yuva Takibi
- **Yuva Uyum & Puanlama Testi:** Balkon filesi, mama/veteriner bütçesi ve ev ortamı gibi kriterlere göre **100 üzerinden güven puanı** hesaplama.
- **Uyum Puanı Rozeti (`living_score_badge.dart`):** Tam ve kompakt rozet görünümleriyle kullanıcı profillerinde (`profile_screen.dart`, `user_profile_screen.dart`), arama sonuçlarında (`search_users_screen.dart`), Pati Akışı kartlarında (`feed_screen.dart`), sahiplenme başvurularında (`adoption_requests_screen.dart`) ve başvuru sohbet başlığında (`adoption_chat_screen.dart`) güven puanını gösterme.
- **Kalıcı Spam Koruması:** Bir ilana başvuru yapıldığında buton anlık ve kalıcı olarak **`Başvuru Yapıldı`** durumuna geçer; uygulama kapatılıp açılsa dahi Firestore akışı üzerinden çift başvuru engellenir.
- **Tekilleştirilmiş Sohbet Mimarisi:** Başvuru süreci ve kullanıcılar arası birebir mesajlaşma tekilleştirilmiş `direct_chats` odaları üzerinden okundu bilgisi (`unreadBy`) ile yönetilir.
- **Sahiplendirme Sonrası 7 / 30 / 90 Gün Takibi:** Sahiplendirilen kedilerin yeni yuvalarına uyum sürecini **7., 30. ve 90. gün** kontrolleriyle adım adım takip etmeye olanak tanıyan kontrol sistemi (`followup_checks_screen.dart`).
- **İlan Durum Yönetimi:** Sahiplendirilen kediler otomatik olarak **`Sahiplendirildi`** etiketiyle yeni başvurulara kapatılır; silinen ilanların bekleyen başvuruları `listing_deleted` olarak güncellenir.

### 🐾 Pati Akışı (Sosyal Topluluk)
- **Anı Paylaşımı:** Fotoğraflı veya metin tabanlı gönderiler (*"Kedinle bir an paylaş..."*).
- **Etkileşim:** Beğeni, yorum, yoruma yanıt verme ve kendi gönderilerini düzenleme / silme.
- **Kullanıcı Arama ve Profiller:** Sadece İlanlar sekmesinde görünen hızlı arama ikonu ile diğer kullanıcıları bulma ve profillerini görüntüleme.
- **Gerçek Zamanlı Bildirimler:** Alt menüdeki rozet ile okunmamış bildirim sayısını anlık takip etme.

### 🎨 Tasarım & Deneyim Detayları
- **Açılış Ekranı & Ses Efekti:** Özel `splash_screen.dart` tasarımı ve sevimli `meow.wav` ses efekti.
- **Misafir Modu:** Giriş yapmadan ilanları gezebilme; korumalı işlemlerde şık yönlendirme kartları (`GuestGateCard`).
- **Favorilerim:** Beğenilen ilanları tek sekmede toplama ve anlık senkronizasyon.

---

## 🔒 Güvenlik & Veri Bütünlüğü (OWASP Mobile)

- **E-posta Doğrulamalı Erişim (`Firestore Rules`):** Yazma ve hassas işlemler `isVerified()` kontrolüyle yalnızca doğrulanmış ve ilgili veriye yetkili kullanıcılara açıktır.
- **Atomik İşlemler (`WriteBatch`):** Mesaj gönderme, bildirim oluşturma, başvuru onaylama/reddetme ve takip planı açma işlemleri tek bir atomik işlemde yürütülür.
- **Güvenli Medya Yükleme (`StorageService` & Cloudinary):** İstemci tarafında **5 MB boyut sınırı**, uzantı kontrolü (`jpg`, `jpeg`, `png`, `webp`, `heic`), zaman aşımı koruması ve yol karakter temizliği (`RegExp`) uygulanır; Cloudinary tarafında `Allowed formats` ve `Overwrite: false` aktiftir.
- **Android Sertleştirmesi (`AndroidManifest.xml`):** `android:allowBackup="false"` ve `android:usesCleartextTraffic="false"` ile yalnızca şifreli **HTTPS** bağlantıları ve güvenli cihaz depolaması zorunlu kılınmıştır.

---

## 🏛️ Veri Akışı ve Koleksiyonlar

```text
Flutter UI (Screens & Widgets)
       │
       ├──► AuthService      ──► Firebase Authentication
       ├──► StorageService   ──► Cloudinary (ilan, gönderi ve profil görsel URL'leri)
       └──► FirestoreService ──► Cloud Firestore Streams
                                     ├── users (profil, bio, livingScore, notifications, followers/following)
                                     ├── cats (ilanlar, durum)
                                     ├── adoption_requests (başvurular)
                                     ├── direct_chats (tekilleştirilmiş sohbetler & messages)
                                     ├── posts (Pati Akışı & comments)
                                     └── followup_checks (7/30/90 gün)
```

---

## 🛠️ Kullanılan Teknolojiler

| Katman | Teknoloji |
| :--- | :--- |
| **Arayüz & Geliştirme** | Flutter, Dart (Material 3) |
| **Kimlik Doğrulama** | Firebase Authentication |
| **Veritabanı** | Cloud Firestore (Gerçek Zamanlı Akışlar) |
| **Görsel Yükleme & URL** | Cloudinary (`storage_service.dart`) |
| **Varlıklar** | Özel ikonlar, hero görseli ve ses efekti (`assets/`) |
| **Tasarım Dili** | Pastel Pembe, Lavanta, Krem & Koyu Mürdüm (`AppTheme`) |

---

## 📂 Proje Mimarisi

```text
miyelo/
├── assets/
│   ├── images/
│   │   ├── app_icon.png                  # Uygulama ikonu
│   │   └── miyelo_hero.png               # Ana/tanıtım görseli
│   ├── screenshots/
│   │   ├── chat.jpeg                     # Sohbet ekran görüntüsü
│   │   ├── detail.jpeg                   # İlan detay ekran görüntüsü
│   │   ├── feed.jpeg                     # Pati Akışı ekran görüntüsü
│   │   ├── filter.jpeg                   # Filtre paneli ekran görüntüsü
│   │   ├── followup.jpeg                 # 7/30/90 gün takip ekran görüntüsü
│   │   ├── home.jpeg                     # İlanlar ana ekran görüntüsü
│   │   ├── profile.jpeg                  # Profil ekran görüntüsü
│   │   └── requests.jpeg                 # Başvurular ekran görüntüsü
│   └── sounds/
│       └── meow.wav                      # Uygulama ses efekti
├── lib/
│   ├── models/
│   │   ├── adoption_request_model.dart   # Sahiplenme başvuru veri modeli
│   │   ├── cat_model.dart                # Kedi ilanı veri modeli
│   │   ├── followup_check_model.dart     # Sahiplendirme sonrası 7/30/90 gün takip modeli
│   │   ├── post_model.dart               # Pati Akışı gönderi modeli
│   │   └── user_model.dart               # Kullanıcı profili ve uyum puanı modeli
│   ├── screens/
│   │   ├── add_cat_screen.dart           # Yeni ilan oluşturma ekranı
│   │   ├── adoption_chat_screen.dart     # Başvuru sohbet ekranı
│   │   ├── adoption_requests_screen.dart # Gelen / giden başvurular
│   │   ├── auth_screen.dart              # Giriş ve kayıt ekranı
│   │   ├── cat_detail_screen.dart        # İlan detay sayfası
│   │   ├── direct_chat_screen.dart       # Birebir mesajlaşma ekranı
│   │   ├── feed_screen.dart              # Pati Akışı sosyal ekranı
│   │   ├── followup_checks_screen.dart   # 7 / 30 / 90 gün takip kontrolleri ekranı
│   │   ├── home_screen.dart              # Ana sayfa, filtreler ve sekme yönetimi
│   │   ├── notifications_screen.dart     # Bildirimler ekranı
│   │   ├── profile_screen.dart           # Kullanıcı profil ekranı
│   │   ├── search_users_screen.dart      # Kullanıcı arama ekranı
│   │   ├── splash_screen.dart            # Açılış ekranı
│   │   └── user_profile_screen.dart      # Diğer kullanıcıların profil ekranı
│   ├── services/
│   │   ├── auth_service.dart             # Firebase Auth & profil işlemleri
│   │   ├── firestore_service.dart        # Firestore CRUD ve gerçek zamanlı streamler
│   │   └── storage_service.dart          # Cloudinary medya yükleme ve URL servisi
│   ├── theme/
│   │   └── app_theme.dart                # Pastel renk paleti ve tema ayarları
│   ├── utils/
│   │   ├── turkey_locations.dart         # 81 il, ilçe ve mizaç etiketleri
│   │   └── user_profile_navigation.dart  # Profil yönlendirme yardımcıları
│   ├── widgets/
│   │   ├── guest_gate_card.dart          # Misafir kullanıcı yönlendirme kartı
│   │   └── living_score_badge.dart       # Yuva uyum puanı rozet bileşeni
│   ├── firebase_options.dart             # Firebase platform yapılandırması
│   └── main.dart                         # Uygulama başlangıç noktası
├── android/
├── ios/
├── linux/
├── macos/
├── test/
├── web/
├── windows/
└── pubspec.yaml
```

---

## ⚙️ Kurulum ve Çalıştırma

### Gereksinimler
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`3.x` veya üzeri)
- Android Studio veya VS Code (Flutter & Dart eklentileriyle)
- Bir Firebase projesi (Authentication ve Cloud Firestore aktif edilmiş)
- Görsel yükleme/URL üretimi için bir **Cloudinary** hesabı (Cloud Name ve Upload Preset)
- Birincil test/sunum hedefi: **Android** (`ios/`, `web/` ve masaüstü iskeletleri mevcuttur)

### Adımlar

1. **Repoyu klonlayın:**
   ```bash
   git clone [https://github.com/meyurahu/miyelo.git](https://github.com/meyurahu/miyelo.git)
   cd miyelo
   ```

2. **Paketleri yükleyin:**
   ```bash
   flutter pub get
   ```

3. **Firebase ve Cloudinary yapılandırmasını ekleyin:**
   - Kendi Firebase projenizden aldığınız `google-services.json` dosyasını `android/app/` klasörüne yerleştirin (`firebase_options.dart` yapınızı kontrol edin).
   - `Firebase Authentication` (E-posta/Şifre) ve `Cloud Firestore` servislerini etkinleştirin.
   - `storage_service.dart` dosyasında Cloudinary bilgilerinizi tanımlayın; `pubspec.yaml` altında `assets/images/`, `assets/screenshots/` ve `assets/sounds/meow.wav` tanımlarının eksiksiz olduğundan emin olun.

4. **Uygulamayı başlatın:**
   ```bash
   flutter devices
   flutter run -d <cihaz_id>
   ```

> **Not:** İlk kurulumda Firestore sorgularına bağlı güvenlik kuralları ve gerekirse birleşik (composite) indekslerin projenizde tanımlı olması gerekir.

---

## 🎤 Sunum Rehberi & Bilinen Sınırlar

- **Uygulama içi anlatım sırası:** Kullanıcı girişi / kayıt (`auth_screen.dart`) → Profil ve Yuva Uyum Testi (`profile.jpeg`) → Filtreleme ve ilan inceleme (`home.jpeg` / `filter.jpeg` / `detail.jpeg`) → Başvuru, uyum rozetiyle inceleme ve sohbet (`requests.jpeg` / `chat.jpeg`) → 7 / 30 / 90 gün takibi (`followup.jpeg`).
- **Sınırlar ve yol haritası:** Harici FCM push bildirim servisi, çoklu dil desteği ve repo düzeyinde ayrı bir `LICENSE` dosyası henüz eklenmemiştir.

---

## 👩‍💻 Geliştirici

**Rukiye Hümeyra Çoban**  
GitHub: [@meyurahu](https://github.com/meyurahu) · İletişim: [humeyracoban1837@gmail.com](mailto:humeyracoban1837@gmail.com)

---

<div align="center">
  <sub>Minik patilere sevgiyle geliştirildi. 🐾</sub>
</div>