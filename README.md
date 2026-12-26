<div align="center">

# 🐾 Miyelo

**Kediler için sıcak yuvalar ve pati severler için güvenli bir sosyal buluşma alanı.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-F48FB1?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-B39DDB?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=3A2449)](https://firebase.google.com)
[![Platform](https://img.shields.io/badge/Platform-Android-81C784?style=for-the-badge&logo=android&logoColor=white)](#)

*Türkiye'nin 81 ilinde güvenli sahiplendirme ilanları, yuva uyum puanlama sistemi ve topluluk akışı bir arada.*

</div>

---

## ✨ Hakkında

**Miyelo**, sahiplenilmeyi bekleyen kedilerle sorumluluk sahibi yeni ailelerini buluşturmayı amaçlayan, sıcak ve kullanıcı dostu tasarıma sahip bir **Flutter** mobil uygulamasıdır. Sıradan bir ilan platformunun ötesine geçerek **Yuva Uyum Testi**, **kalıcı spam korumalı başvuru kilidi** ve **Pati Akışı** sosyal bölümüyle uçtan uca bir deneyim sunar.

---

## 🚀 Öne Çıkan Özellikler

### 🏡 Sahiplendirme İlanları ve Gelişmiş Filtreleme
* **81 İl ve İlçe Desteği:** Türkiye'deki tüm şehir ve ilçeleri kapsayan dinamik konum yapısı (`turkey_locations.dart`).
* **Çoklu Filtre Paneli:** Şehir, ilçe, cinsiyet, yaş aralığı (`0-3`, `4-6`, `7-12`, `12+ ay`) ve genişletilmiş mizaç etiketleriyle anlık süzme.
* **Aktif Filtre Rozeti:** Seçili filtre sayısını gösteren buton (`Filtrele (n)`) ve tek dokunuşla temizleme.
* **Kapak Fotoğrafı Seçimi:** İlan oluştururken 1–5 arası fotoğraf ekleme ve kapak görselini belirleme.

### 🛡️ Güvenli Başvuru ve Yuva Uyum Sistemi
* **Yuva Uyum & Puanlama Testi:** Balkon filesi, mama/veteriner bütçesi ve ev ortamı gibi kriterlere göre **100 üzerinden güven puanı** hesaplama.
* **Kalıcı Spam Koruması:** Bir ilana başvuru yapıldığında buton anlık ve kalıcı olarak **`Başvuru Yapıldı`** durumuna geçer; uygulama kapatılıp açılsa dahi Firestore akışı üzerinden çift başvuru engellenir.
* **İlan Durum Yönetimi:** Sahiplendirilen kediler otomatik olarak **`Sahiplendirildi`** etiketiyle yeni başvurulara kapatılır.

### 🐾 Pati Akışı (Sosyal Topluluk)
* **Anı Paylaşımı:** Fotoğraflı veya metin tabanlı gönderiler (*"Kedinle bir an paylaş..."*).
* **Etkileşim:** Beğeni, yorum, yoruma yanıt verme ve kendi gönderilerini düzenleme / silme.
* **Gerçek Zamanlı Bildirimler:** Alt menüdeki rozet ile okunmamış bildirim sayısını anlık takip etme.

### 👤 Kullanıcı Deneyimi ve Erişim
* **Misafir Modu:** Giriş yapmadan ilanları gezebilme; favorileme, ilan ekleme ve başvuru gibi korumalı işlemlerde şık yönlendirme kartları (`GuestGateCard`).
* **Kullanıcı Arama:** Sadece İlanlar sekmesinde görünen hızlı arama ikonu.
* **Favorilerim:** Beğenilen ilanları tek sekmede toplama ve anlık senkronizasyon.

---

## 🛠️ Kullanılan Teknolojiler

| Katman | Teknoloji |
| :--- | :--- |
| **Arayüz & Geliştirme** | Flutter, Dart (Material 3) |
| **Kimlik Doğrulama** | Firebase Authentication |
| **Veritabanı** | Cloud Firestore (Gerçek Zamanlı Akışlar) |
| **Medya & Depolama** | Firebase Storage / Yerel Dosya Desteği |
| **Tasarım Dili** | Pastel Pembe, Lavanta, Krem & Koyu Mürdüm (`AppTheme`) |

---

## 📂 Proje Mimarisi

```text
lib/
├── models/
│   ├── adoption_request_model.dart   # Sahiplenme başvuru veri modeli
│   ├── cat_model.dart                # Kedi ilanı veri modeli
│   └── user_model.dart               # Kullanıcı profili ve uyum puanı modeli
├── screens/
│   ├── add_cat_screen.dart           # Yeni ilan oluşturma ekranı
│   ├── adoption_requests_screen.dart # Gelen / giden başvurular
│   ├── auth_screen.dart              # Giriş ve kayıt ekranı
│   ├── cat_detail_screen.dart        # İlan detay sayfası
│   ├── feed_screen.dart              # Pati Akışı sosyal ekranı
│   ├── home_screen.dart              # Ana sayfa, filtreler ve sekme yönetimi
│   ├── notifications_screen.dart     # Bildirimler ekranı
│   ├── profile_screen.dart           # Kullanıcı profil ekranı
│   └── search_users_screen.dart      # Kullanıcı arama ekranı
├── services/
│   ├── auth_service.dart             # Firebase Auth & profil işlemleri
│   └── firestore_service.dart        # Firestore CRUD ve gerçek zamanlı streamler
├── theme/
│   └── app_theme.dart                # Pastel renk paleti ve tema ayarları
├── utils/
│   └── turkey_locations.dart         # 81 il, ilçe ve mizaç etiketleri
└── widgets/
    └── guest_gate_card.dart          # Misafir kullanıcı yönlendirme kartı
```

---

## ⚙️ Kurulum ve Çalıştırma

### Gereksinimler
* [Flutter SDK](https://docs.flutter.dev/get-started/install) (`3.x` veya üzeri)
* Android Studio veya VS Code (Flutter & Dart eklentileriyle)
* Bir Firebase projesi (Auth ve Cloud Firestore aktif edilmiş)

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

3. **Firebase yapılandırmasını ekleyin:**
   * Kendi Firebase projenizden aldığınız `google-services.json` dosyasını `android/app/` klasörüne yerleştirin.
   * `Firebase Authentication` (E-posta/Şifre) ve `Cloud Firestore` servislerini etkinleştirin.

4. **Uygulamayı başlatın:**
   ```bash
   flutter devices
   flutter run -d <cihaz_id>
   ```

---

## 👩‍💻 Geliştirici

**Rukiye Hümeyra Çoban**  
GitHub: [@meyurahu](https://github.com/meyurahu) · İletişim: [humeyracoban1837@gmail.com](mailto:humeyracoban1837@gmail.com)

---

<div align="center">
  <sub>Minik patilere sevgiyle geliştirildi. 🐾</sub>
</div>
