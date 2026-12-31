# Clean Camera

Aplikasi Flutter kamera minimalis tanpa iklan, analytics, atau pelacakan.

## Menjalankan

1. Pasang Flutter stable dan Android SDK / Xcode.
2. Jalankan `flutter pub get`.
3. Jalankan `flutter run` pada perangkat fisik dengan kamera.

Foto, video, dan paket Live disimpan di penyimpanan aplikasi; salinan media
disimpan ke galeri sistem. Untuk foto/video, izin galeri diminta ketika
menyimpan. Izin mikrofon opsional: video tetap dapat direkam tanpa audio.

## Batas Live Photo

Implementasi Flutter membuat paket lokal JPG+klip kamera+JSON. Plugin `camera`
tidak memberi akses ke rolling buffer video yang diperlukan untuk mengambil
1,5 detik sebelum dan sesudah shutter, sehingga klip kompatibilitas saat ini
direkam setelah foto (MP4 di Android; format bawaan plugin di iOS). Live Photo
native iOS harus ditambahkan melalui AVFoundation/Swift dan belum diintegrasikan.
HEIC hanya digunakan jika dukungan native iOS ditambahkan dan tersedia; format
default aplikasi ini JPEG.

Pilihan rasio pada implementasi Flutter mengubah framing preview. Resolusi
sensor/encoding rasio tetap ditentukan oleh perangkat dan plugin kamera.
