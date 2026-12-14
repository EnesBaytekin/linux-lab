#!/usr/bin/env bash
# =============================================================================
# lab-kur.sh  --  Linux eğitimi lab ortamını kurar
#
# Kullanım:
#   curl -fsSL https://raw.githubusercontent.com/<kullanici>/<repo>/main/lab-kur.sh | bash
#   bash lab-kur.sh
#
# Her şey $LAB_DIR altına (varsayılan: $HOME/lab) kurulur. sudo gerekmez,
# sisteme dokunulmaz. Tüm veri deterministiktir: her makinede aynı dosyalar
# ve aynı sayılar oluşur. Yapı LAB-SPEC.md ile birebir uyumludur.
#
# Güvenlik: tüm kod fonksiyonların içindedir, en sonda tek bir "main" çağrısı
# vardır. Yarım inen bir dosya hiçbir şey çalıştırmaz.
# =============================================================================
set -euo pipefail

LAB_DIR="${LAB_DIR:-$HOME/lab}"

C_BOLD=""
C_OK=""
C_WARN=""
C_OFF=""

# -----------------------------------------------------------------------------
# Yardımcılar
# -----------------------------------------------------------------------------

setup_colors() {
  if [ -t 1 ]; then
    C_BOLD=$'\033[1m'
    C_OK=$'\033[32m'
    C_WARN=$'\033[33m'
    C_OFF=$'\033[0m'
  fi
}

say() {
  printf '%s[lab]%s %s\n' "$C_BOLD" "$C_OFF" "$*"
}

warn() {
  printf '%s[lab]%s %s%s%s\n' "$C_BOLD" "$C_OFF" "$C_WARN" "$*" "$C_OFF"
}

# touch -d için "YYYY-MM-DD HH:MM" üretir: stamp YIL AY GUN SAAT DAKIKA
stamp() {
  printf '%04d-%02d-%02d %02d:%02d' "$1" "$2" "$3" "$4" "$5"
}

# Uzantıya göre "magic bytes" yazar (stdout'a). Argüman: küçük harfli uzantı.
write_header() {
  case "$1" in
    pdf)
      printf '%%PDF-1.4\n%%\xe2\xe3\xcf\xd3\n'
      ;;
    jpg|jpeg)
      printf '\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00'
      ;;
    png)
      printf '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89'
      ;;
    zip|docx|xlsx)
      printf 'PK\x03\x04\x14\x00\x00\x00\x08\x00'
      ;;
    mp3)
      printf 'ID3\x03\x00\x00\x00\x00\x00\x00'
      ;;
    iso)
      head -c 32768 /dev/zero
      printf '\x01CD001\x01\x00'
      ;;
    *)
      :
      ;;
  esac
}

# Sahte ikili dosya: make_fake YOL BOYUT_KB MTIME
make_fake() {
  local path="$1" size=$(( $2 * 1024 )) mtime="$3" ext cur
  ext="${path##*.}"
  ext="${ext,,}"
  write_header "$ext" > "$path"
  cur=$(( $(wc -c < "$path") ))
  if [ "$size" -gt "$cur" ]; then
    head -c $(( size - cur )) /dev/zero >> "$path"
  fi
  touch -d "$mtime" "$path"
}

# Anlamlı kısa Türkçe metinler (6 çeşit)
turkish_text() {
  case $(( $1 % 6 )) in
    0) cat <<'EOF'
Toplantı Notları

Katılımcılar: Ayşe, Mehmet, Can
Gündem:
  1. Haftalık sevkiyat planı gözden geçirildi.
  2. Depo sayımı için tarih belirlendi.
  3. Yeni barkod yazıcıları sipariş edilecek.
Sonraki toplantı: gelecek hafta Salı, saat 10:00.
EOF
      ;;
    1) cat <<'EOF'
Alışveriş listesi

- ekmek
- süt (2 litre)
- yumurta
- zeytin ve peynir
- çay, şeker
- deterjan
Not: Cumartesi pazara gitmeyi unutma.
EOF
      ;;
    2) cat <<'EOF'
Yapılacaklar

[x] Sunucuya SSH ile bağlan
[x] Paketleri güncelle
[ ] Yedekleme betiğini yaz
[ ] Cron ile her gece çalıştır
[ ] Log dosyalarını incele
Hatırlatma: değişiklik yapmadan önce her zaman yedek al.
EOF
      ;;
    3) cat <<'EOF'
Okuma notları

Linux çekirdeği 1991 yılında Linus Torvalds tarafından yazılmaya başlandı.
Dağıtımlar (Ubuntu, Debian, Fedora) çekirdeğin etrafına araçlar ve paket
yönetimi ekler. Her şey bir dosyadır: aygıtlar, süreçler ve ayarlar bile.
Komut satırı ilk başta zor görünür, ama tekrarla kolaylaşır.
EOF
      ;;
    4) cat <<'EOF'
Ders notları

Dosya izinleri üç gruba ayrılır: sahip, grup ve diğerleri.
Her grup için okuma (r), yazma (w) ve çalıştırma (x) hakkı vardır.
Örnek: chmod 640 dosya.txt  ->  sahip okur/yazar, grup okur, diğerleri hiçbir şey.
Dizinlerde x hakkı, içine girebilmek anlamına gelir.
EOF
      ;;
    *) cat <<'EOF'
Merhaba,

Bu dosya eğitim laboratuvarı için hazırlanmış örnek bir metindir.
İçinde önemli bir bilgi yok; amaç dosya işlemlerini denemektir.
Dosyayı taşıyabilir, kopyalayabilir, yeniden adlandırabilir ya da
silebilirsiniz. Gerekirse lab-kur.sh betiğini yeniden çalıştırıp
her şeyi sıfırdan kurabilirsiniz.
EOF
      ;;
  esac
}

# Uzantıya göre uygun dosyayı üretir: make_any YOL MTIME SEED
make_any() {
  local path="$1" mtime="$2" n="$3" base ext kb lo hi
  base="${path%.bak}"
  ext="${base##*.}"
  ext="${ext,,}"
  case "$ext" in
    pdf)          lo=20; hi=300 ;;
    jpg|jpeg|png) lo=30; hi=300 ;;
    docx|xlsx)    lo=15; hi=120 ;;
    zip|mp3)      lo=50; hi=300 ;;
    *)            lo=0;  hi=0 ;;
  esac
  if [ "$hi" -eq 0 ]; then
    turkish_text "$n" > "$path"
    touch -d "$mtime" "$path"
  else
    kb=$(( lo + (n * 7919 + 13) % (hi - lo + 1) ))
    make_fake "$path" "$kb" "$mtime"
  fi
}

# -----------------------------------------------------------------------------
# Kurulum öncesi
# -----------------------------------------------------------------------------

prepare_target() {
  LAB_DIR="${LAB_DIR%/}"
  if [ -z "$LAB_DIR" ] || [ "$LAB_DIR" = "$HOME" ]; then
    warn "Geçersiz hedef klasör: '$LAB_DIR'. Kurulum iptal edildi."
    exit 1
  fi
  if [ -e "$LAB_DIR" ]; then
    local old="${LAB_DIR}.eski-$(date +%Y%m%d-%H%M%S)"
    local k=1
    while [ -e "$old" ]; do
      old="${LAB_DIR}.eski-$(date +%Y%m%d-%H%M%S)-$k"
      k=$(( k + 1 ))
    done
    mv "$LAB_DIR" "$old"
    warn "Var olan lab klasörü yana taşındı: $old"
  fi
  mkdir -p "$LAB_DIR"
}

# -----------------------------------------------------------------------------
# indirilenler/  (Mini Lab A)
# -----------------------------------------------------------------------------

make_indirilenler() {
  say "indirilenler hazırlanıyor…"
  local dir="$LAB_DIR/indirilenler" name kb n=0 mtime
  mkdir -p "$dir"
  while IFS='|' read -r name kb; do
    n=$(( n + 1 ))
    mtime=$(stamp 2026 11 $(( 1 + (n * 7) % 28 )) $(( 8 + (n * 5) % 12 )) $(( (n * 13) % 60 )))
    if [ "$kb" = "-" ]; then
      turkish_text "$n" > "$dir/$name"
      touch -d "$mtime" "$dir/$name"
    else
      make_fake "$dir/$name" "$kb" "$mtime"
    fi
  done <<'LIST'
fatura.pdf|84
rapor.pdf|126
sozlesme-taslak.pdf|212
Kullanim Kilavuzu.pdf|298
sunum-notlari.pdf|57
CV son hali.docx|38
dilekce.docx|24
Proje Plani.docx|71
butce-2026.xlsx|46
stok-listesi.xlsx|33
Öğrenci Listesi.xlsx|29
TATIL.JPG|240
IMG_0042.JPG|188
IMG_0043.JPG|203
manzara.jpg|152
profil-foto.jpg|96
tatil-fotoğrafı.jpg|171
ekran-goruntusu.png|64
logo.png|18
diyagram.png|45
sarki-1.mp3|310
sarki-2.mp3|275
podcast-bolum-3.mp3|290
zil-sesi.mp3|42
yedek-2026.zip|130
proje-dosyalari.zip|215
eski-fotograflar.zip|260
ubuntu-mini.iso|64
Toplantı Notları.txt|-
Yeni Belge.txt|-
Yeni Belge (1).txt|-
notlar.txt|-
alisveris-listesi.txt|-
readme.txt|-
todo.txt|-
ders-notlari.txt|-
LIST
  # Kopyalar: içerik birebir aynı (cmp / md5sum ile görülür)
  cp -p "$dir/fatura.pdf" "$dir/fatura (1).pdf"
  cp -p "$dir/rapor.pdf" "$dir/rapor (2).pdf"
  cp -p "$dir/butce-2026.xlsx" "$dir/butce-2026 (1).xlsx"
  touch -d "$(stamp 2026 11 20 14 5)" "$dir/fatura (1).pdf" "$dir/rapor (2).pdf" "$dir/butce-2026 (1).xlsx"
}

# -----------------------------------------------------------------------------
# arsiv/  (Mini Lab B)
# -----------------------------------------------------------------------------

arsiv_items() {  # DEPARTMAN YIL_INDEKSI
  case "$1" in
    muhasebe)
      printf 'fatura-%03d.pdf\n' $(( 9 + $2 * 8 ))
      printf '%s\n' bilanco.xlsx maas-bordro.xlsx gider-ozeti.txt vergi-beyani.pdf
      ;;
    depo)
      printf '%s\n' stok-sayim.xlsx
      printf 'irsaliye-%03d.pdf\n' $(( 44 + $2 * 15 ))
      printf '%s\n' sevkiyat-raporu.txt palet-sayimi.xlsx depo-plani.png
      ;;
    it)
      printf '%s\n' envanter.txt yedek-raporu.txt ag-semasi.png lisans-listesi.xlsx kurulum-notlari.txt
      ;;
  esac
}

make_arsiv() {
  say "arşiv hazırlanıyor…"
  local dir="$LAB_DIR/arsiv" year dept name n=0 yi=0 mtime
  mkdir -p "$dir"
  for year in 2023 2024 2025; do
    for dept in muhasebe depo it; do
      while IFS= read -r name; do
        n=$(( n + 1 ))
        mtime=$(stamp "$year" $(( 1 + (n * 5) % 12 )) $(( 1 + (n * 11) % 28 )) $(( 8 + (n * 3) % 10 )) $(( (n * 17) % 60 )))
        if [ "${name##*.}" = "txt" ]; then
          { printf 'Kuzey Lojistik - %s departmanı - %s\n\n' "$dept" "$year"; turkish_text "$n"; } > "$dir/$year-$dept-$name"
          touch -d "$mtime" "$dir/$year-$dept-$name"
        else
          make_any "$dir/$year-$dept-$name" "$mtime" "$n"
        fi
      done < <(arsiv_items "$dept" "$yi")
    done
    yi=$(( yi + 1 ))
  done

  # Çöp dosyalar: .tmp (6), .bak (5), boş (4)
  for name in 2024-depo-gecici.tmp 2023-it-onizleme.tmp 2023-muhasebe-gecici.tmp \
              2024-it-cache.tmp 2025-muhasebe-taslak.tmp 2025-depo-onizleme.tmp \
              2024-depo-stok-sayim.xlsx.bak 2023-muhasebe-bilanco.xlsx.bak \
              2025-it-envanter.txt.bak 2024-muhasebe-fatura-017.pdf.bak \
              2023-depo-irsaliye-044.pdf.bak; do
    n=$(( n + 1 ))
    mtime=$(stamp "${name:0:4}" $(( 1 + (n * 5) % 12 )) $(( 1 + (n * 11) % 28 )) 16 $(( (n * 7) % 60 )))
    make_any "$dir/$name" "$mtime" "$n"
  done
  for name in 2025-it-bos.txt 2024-muhasebe-bos.txt 2023-depo-bos.txt 2025-muhasebe-notlar.txt; do
    n=$(( n + 1 ))
    : > "$dir/$name"
    touch -d "$(stamp "${name:0:4}" $(( 1 + (n * 5) % 12 )) 15 12 0)" "$dir/$name"
  done
}

# -----------------------------------------------------------------------------
# labirent/  (Mini Lab C)
# -----------------------------------------------------------------------------

make_labirent() {
  say "labirent kuruluyor…"
  local root="$LAB_DIR/labirent" d
  mkdir -p "$root"

  # Dizinler (hepsi 6 seviyeyi aşmaz). Boş olanlar en sonda işaretli.
  for d in \
    "sol/koridor-a/oda-1" \
    "sol/koridor-a/oda-2/sandik" \
    "sol/koridor-b/bos-kat" \
    "sol/koridor-b/kazan-dairesi/eski-kayitlar" \
    "orta/kutuphane/raf-1" \
    "orta/kutuphane/raf-2" \
    "orta/kutuphane/raf-3/depo/kutu-7" \
    "orta/atolye/tezgah" \
    "orta/atolye/kiler" \
    "sag/kapi-1/dar-gecit/cikmaz" \
    "sag/kapi-2/sessiz-oda" \
    "sag/kapi-3/gizli oda/merdiven/zemin-alti/kasa"; do
    mkdir -p "$root/$d"
  done

  # --- ipucu zinciri: kök -> sag -> kapi-3 -> gizli oda -> merdiven -> zemin-alti -> kasa
  cat > "$root/ipucu.txt" <<'EOF'
LABİRENTE HOŞ GELDİNİZ

Burada üç yol var: sol, orta ve sag. Hangi klasörlerin olduğunu "ls" ile görebilirsiniz.
Efsaneye göre hazine hep SAĞ tarafta saklanır.

Sıradaki adım: "cd sag" ile içeri girin ve oradaki ipucu.txt dosyasını okuyun (cat ipucu.txt).
Yanlış yola girerseniz "cd .." ile bir üst klasöre dönebilirsiniz.
EOF
  cat > "$root/sag/ipucu.txt" <<'EOF'
Doğru yoldasınız.

Burada üç kapı var: kapi-1, kapi-2 ve kapi-3. İlk iki kapı çıkmaz sokaktır.
Üçüncü kapıdan devam edin: "cd kapi-3" ve oradaki ipucu.txt dosyasını okuyun.
EOF
  cat > "$root/sag/kapi-3/ipucu.txt" <<'EOF'
Üçüncü kapının ardındasınız.

Sağdaki kapının ardında adında BOŞLUK olan bir oda var. Boşluklu adları kabuğa
tek parça olarak vermek için tırnak kullanın:  cd "gizli oda"
(Tab tuşuyla otomatik tamamlama da işe yarar.)
Odanın içindeki ipucu.txt dosyasına bakın.
EOF
  cat > "$root/sag/kapi-3/gizli oda/ipucu.txt" <<'EOF'
Gizli odaya girdiniz. Ama hazine burada değil.

Gizli dosyalar "ls -a" olmadan görünmez; adı nokta ile başlayan her şey gizlidir.
Şimdilik aşağı inin: "cd merdiven" ve oradaki ipucu.txt dosyasını okuyun.
EOF
  cat > "$root/sag/kapi-3/gizli oda/merdiven/ipucu.txt" <<'EOF'
Merdivendesiniz. Bir kat daha aşağı: "cd zemin-alti".
Orada iki şey var: bir ipucu ve son klasöre giden yol.
EOF
  cat > "$root/sag/kapi-3/gizli oda/merdiven/zemin-alti/ipucu.txt" <<'EOF'
Neredeyse vardınız.

Son klasörün adı "kasa". İçeri girin ve "ls" yazın: bir ipucu dosyası görürsünüz.
Ama asıl hazine görünmüyor... Bu yüzden "ls -a" kullanın.
EOF
  cat > "$root/sag/kapi-3/gizli oda/merdiven/zemin-alti/kasa/ipucu.txt" <<'EOF'
Kasadasınız!

Hazine dosyasının adı nokta ile başlıyor, bu yüzden "ls" onu göstermez.
"ls -a" ile görün, ardından "cat .hazine.txt" ile okuyun.
EOF
  cat > "$root/sag/kapi-3/gizli oda/merdiven/zemin-alti/kasa/.hazine.txt" <<'EOF'
TEBRİKLER! Hazineyi buldunuz.

Gizli dosyaları listelemeyi, boşluklu klasör adlarını kullanmayı ve ipuçlarını
takip etmeyi başardınız. Gerçek bir Linux kullanıcısı gibi gezindiniz.

Hazine kodu: LINUX-2026-TUX
EOF

  # --- yanlış yol ipuçları
  cat > "$root/sol/ipucu.txt" <<'EOF'
Burası yanlış yol, hazine burada değil.
"cd .." ile bir üst klasöre dönün ve başka bir yol deneyin.
EOF
  cat > "$root/orta/ipucu.txt" <<'EOF'
Orta yol dolambaçlıdır ve çoğu kişiyi kaybettirir.
Kütüphanede birkaç eski kutu var ama hazine yok. Geri dönüp "sag" yolunu deneyin.
EOF

  # --- yem dosyalar
  cat > "$root/sol/koridor-a/oda-2/sandik/hazine.txt" <<'EOF'
Bu bir yem! Gerçek hazinenin adı noktayla başlar ve "ls" ile görünmez.
EOF
  cat > "$root/orta/kutuphane/raf-2/sifreler.txt" <<'EOF'
admin: 12345
kasa: 0000
(Bunlar sahte, aldanmayın.)
EOF
  cat > "$root/sag/kapi-1/dar-gecit/duvar.txt" <<'EOF'
Çıkmaz sokak. Duvardan başka bir şey yok.
EOF
  cat > "$root/sag/kapi-2/sessiz-oda/harita.txt" <<'EOF'
SAHTE HARİTA: "Hazine kuzey kulesinin altında." Böyle bir kule yok.
EOF
  cat > "$root/sol/koridor-a/oda-2/not.txt" <<'EOF'
Bu odadan sandığa gidebilirsiniz ama sandık boş sayılır.
EOF
  cat > "$root/orta/kutuphane/raf-1/kitap-listesi.txt" <<'EOF'
1. Unix Felsefesi
2. Kabuk Programlamaya Giriş
3. Ağ Yönetimi El Kitabı
EOF
  cat > "$root/orta/atolye/tezgah/alet-listesi.txt" <<'EOF'
çekiç, tornavida, pense, lehim teli, multimetre
EOF

  # --- en eski dosya (2024-01-01) ve en büyük dosya (~5 MB)
  cat > "$root/sol/koridor-b/kazan-dairesi/eski-kayitlar/bakim-defteri.txt" <<'EOF'
Kazan dairesi bakım defteri

01.01.2024  Yıllık bakım yapıldı, filtreler değişti.
Sonraki bakım: 01.01.2025
EOF
  head -c 5242880 /dev/zero > "$root/orta/kutuphane/raf-3/depo/kutu-7/eski-yedek.dat"

  # --- tarihler: hepsi 2026, tek istisna 2024-01-01 10:00 (dizinler dahil, en son)
  find "$root" -exec touch -d "2026-12-10 09:00" {} +
  touch -d "2024-01-01 10:00" "$root/sol/koridor-b/kazan-dairesi/eski-kayitlar/bakim-defteri.txt"
}

# -----------------------------------------------------------------------------
# fotograflar/  (Mini Lab D)
# -----------------------------------------------------------------------------

make_fotograflar() {
  say "fotoğraflar hazırlanıyor…"
  local dir="$LAB_DIR/fotograflar" stampname d t n=0 kb mtime
  mkdir -p "$dir"
  for stampname in \
    20240203_101512 20240203_101544 20240217_164201 20240309_120733 \
    20240321_083015 20240505_190522 20240518_143310 20240614_075947 \
    20240707_211806 20240721_131229 20240909_175533 20241102_093807 \
    20250105_112456 20250119_152033 20250214_184719 20250302_100908 \
    20250308_130145 20250412_160322 20250426_090711 20250608_201437 \
    20250622_113359 20250810_142608 20251005_171944 20251123_085526 \
    20251228_194043; do
    n=$(( n + 1 ))
    d="${stampname%_*}"
    t="${stampname#*_}"
    mtime="${d:0:4}-${d:4:2}-${d:6:2} ${t:0:2}:${t:2:2}:${t:4:2}"
    kb=$(( 40 + (n * 7919 + 13) % 260 ))
    make_fake "$dir/IMG_${stampname}.jpg" "$kb" "$mtime"
  done
  for stampname in \
    "2025-03-14 at 10.22.31" "2025-03-14 at 10.22.45" "2025-05-02 at 18.05.10" \
    "2025-07-21 at 09.41.58" "2025-11-30 at 20.13.07"; do
    n=$(( n + 1 ))
    d="${stampname%% at *}"
    t="${stampname##* at }"
    mtime="$d ${t//./:}"
    kb=$(( 40 + (n * 7919 + 13) % 260 ))
    make_fake "$dir/WhatsApp Image ${stampname}.jpeg" "$kb" "$mtime"
  done
}

# -----------------------------------------------------------------------------
# loglar/
# -----------------------------------------------------------------------------

make_access_log() {
  # 2000 satır, 1-7 Aralık 2026, zirve saat 14. i*7919+13 (mod 1000) her
  # değeri tam iki kez üretir, bu yüzden IP başına istek sayısı kesindir.
  awk 'function hsh(x, k,   v, m) { split("0.6180339887 0.4142135624 0.7320508076 0.2360679775 0.6457513111 0.3166247904 0.6055512755 0.3588989435 0.7958315233 0.3851648071", m, " "); v = x * m[k] + 0.37 * k; return v - int(v) }
  BEGIN {
    split("2 2 2 2 2 2 4 8 14 20 24 28 22 30 40 32 26 18 10 6 4 3 2 2", hw, " ")
    nc = split("10.10.1.23:95 10.10.3.14:80 10.10.1.50:66 10.10.2.41:52 185.220.101.7:46 " \
               "10.10.1.8:43 10.10.2.17:41 10.10.3.22:39 10.10.1.31:37 10.10.2.5:35 " \
               "10.10.3.9:34 10.10.1.44:33 10.10.2.60:32 10.10.3.71:31 10.10.1.12:30 " \
               "10.10.2.28:29 10.10.3.35:28 10.10.1.66:27 10.10.2.90:26 10.10.3.48:25 " \
               "10.10.1.77:24 10.10.2.33:23 10.10.3.19:22 10.10.1.5:38 " \
               "203.0.113.5:20 198.51.100.12:15 203.0.113.77:12 198.51.100.40:9 185.220.101.4:8", cl, " ")
    pos = 0
    for (c = 1; c <= nc; c++) {
      split(cl[c], kv, ":")
      ip[c] = kv[1]
      for (k = 0; k < kv[2]; k++) { owner[pos] = c; pos++ }
    }
    np = split("/takip:28:1534:300 /:15:1024:0 /index.html:8:1024:0 /api/sevkiyat:14:812:600 " \
               "/api/stok:9:640:400 /iletisim:5:2048:0 /favicon.ico:6:318:0 /robots.txt:2:68:0 " \
               "/admin:2:153:0 /eski-sayfa:3:153:0 /urunler:3:153:0 /kampanya.html:2:153:0 " \
               "/assets/logo.png:2:153:0 /sitemap.xml:1:153:0", pl, " ")
    cum = 0
    for (j = 1; j <= np; j++) {
      split(pl[j], pv, ":")
      pth[j] = pv[1]; cum += pv[2]; pcum[j] = cum; pbase[j] = pv[3]; pvar[j] = pv[4]
    }
    ns = split("/wp-login.php:40 /admin:25 /.env:20 /wp-admin/:8 /.git/config:7", sl, " ")
    cum = 0
    for (j = 1; j <= ns; j++) { split(sl[j], sv, ":"); spth[j] = sv[1]; cum += sv[2]; scum[j] = cum }
    ua[1] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    ua[2] = "Mozilla/5.0 (X11; Linux x86_64; rv:121.0) Gecko/20100101 Firefox/121.0"
    ua[3] = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Mobile/15E148 Safari/604.1"
    sua[1] = "python-requests/2.31.0"
    sua[2] = "Mozilla/5.0 zgrab/0.x"
    i = 0
    for (d = 1; d <= 7 && i < 2000; d++)
      for (h = 0; h < 24 && i < 2000; h++) {
        n = hw[h + 1]; span = int(3600 / n)
        for (k = 0; k < n && i < 2000; k++) {
          sec = int(k * 3600 / n) + int(hsh(i, 1) * span)
          mi = int(sec / 60); ss = sec % 60
          r = (i * 7919 + 13) % 1000
          c = owner[r]; addr = ip[c]
          method = "GET"; ref = "-"
          if (addr == "185.220.101.7") {
            q = int(hsh(i, 2) * 100)
            for (j = 1; j <= ns; j++) if (q < scum[j]) break
            path = spth[j]
            if (path == "/admin") st = 403
            else if (path == "/.env" && int(hsh(i, 3) * 4) == 0) st = 403
            else st = 404
            if (path == "/wp-login.php" && hsh(i, 4) < 0.3) method = "POST"
            bytes = 153
            agent = sua[1 + int(hsh(i, 5) * 2)]
          } else {
            q = int(hsh(i, 2) * 100)
            for (j = 1; j <= np; j++) if (q < pcum[j]) break
            path = pth[j]
            s2 = hsh(i, 6)
            if (path == "/admin") st = 403
            else if (pbase[j] == 153) st = 404
            else if (path ~ /^\/api\//) st = (s2 < 0.08) ? 500 : 200
            else st = (s2 < 0.07) ? 301 : 200
            bytes = pbase[j]
            if (pvar[j] > 0) bytes += int(hsh(i, 7) * pvar[j])
            if (st == 301) bytes = 169
            if (st == 500) bytes = 177
            if (path == "/api/sevkiyat" && hsh(i, 8) < 0.2) method = "POST"
            agent = ua[1 + (c % 3)]
            if (path ~ /^\/api\// && hsh(i, 9) < 0.5) agent = "curl/8.5.0"
            if (path == "/takip" && addr ~ /^10\./ && hsh(i, 10) < 0.2) ref = "http://ubuntu-lab/"
          }
          printf "%s - - [%02d/Dec/2026:%02d:%02d:%02d +0300] \"%s %s HTTP/1.1\" %d %d \"%s\" \"%s\"\n", \
                 addr, d, h, mi, ss, method, path, st, bytes, ref, agent
          i++
        }
      }
  }' > "$LAB_DIR/loglar/access.log"
}

make_auth_log() {
  # 300 satır, 1-6 Aralık 2026. Geçersiz kullanıcı sıralaması kesindir:
  # admin 41, test 29, oracle 22, ubuntu 17, postgres 12, git 8, user 5.
  awk 'function hsh(x, k,   v, m) { split("0.6180339887 0.4142135624 0.7320508076 0.2360679775 0.6457513111 0.3166247904 0.6055512755 0.3588989435 0.7958315233 0.3851648071", m, " "); v = x * m[k] + 0.37 * k; return v - int(v) }
  function gcd(a, b, t) { while (b) { t = a % b; a = b; b = t } return a }
  function ts(t, extra,   dd, ss) {
    t += extra; dd = 1 + int(t / 86400); ss = t % 86400
    return sprintf("Dec %2d %02d:%02d:%02d", dd, int(ss / 3600), int((ss % 3600) / 60), ss % 60)
  }
  BEGIN {
    host = "ubuntu-lab"
    m = 0
    nj = split("admin:41 test:29 oracle:22 ubuntu:17 postgres:12 git:8 user:5", iu, " ")
    for (j = 1; j <= nj; j++) { split(iu[j], kv, ":"); for (k = 0; k < kv[2]; k++) ev[m++] = "I:" kv[1] }
    for (k = 0; k < 18; k++) ev[m++] = "R:root"
    nj = split("ali ali ali can can elif", vu, " ")
    for (j = 1; j <= nj; j++) ev[m++] = "V:" vu[j]
    nj = split("ali:8 can:3 elif:3", au, " ")
    for (j = 1; j <= nj; j++) { split(au[j], kv, ":"); for (k = 0; k < kv[2]; k++) ev[m++] = "A:" kv[1] }
    nj = split("ali:20 can:10 elif:8", su, " ")
    for (j = 1; j <= nj; j++) { split(su[j], kv, ":"); for (k = 0; k < kv[2]; k++) ev[m++] = "S:" kv[1] }
    N = m
    P = 97; while (gcd(P, N) != 1) P++
    nb = split("185.220.101.4 185.220.101.4 185.220.101.9 203.0.113.50 198.51.100.23", bad, " ")
    nc = split("/usr/bin/apt update;/usr/bin/apt install -y nginx;/usr/bin/systemctl restart nginx;" \
               "/usr/bin/systemctl status ssh;/usr/bin/journalctl -xe;/usr/sbin/useradd -m ayse;" \
               "/usr/bin/tail -f /var/log/auth.log;/usr/sbin/ufw status;/usr/bin/cat /var/log/syslog;" \
               "/usr/bin/less /var/log/auth.log;/usr/sbin/usermod -aG sudo can;/usr/bin/crontab -l", cmd, ";")
    fp["ali"] = "SHA256:Kx3v0pQ1m9ZtR7yH2dLw8aNfB5cUe4JgXoVsPiYt6Dk"
    fp["can"] = "SHA256:q7ZbT2nWc8HfLr1VxMd5uYe0GkAoJs3PiXt9RhNw4Bv"
    fp["elif"] = "SHA256:Lm4Dz9Xa1SgUo6BwTc2KfVn8YhQe5RjPi0Ht3NvA7Xk"
    uid["ali"] = 1000; uid["can"] = 1001; uid["elif"] = 1002
    lip["ali"] = "10.10.1.50"; lip["can"] = "10.10.2.41"; lip["elif"] = "10.10.3.14"
    for (e = 0; e < N; e++) {
      split(ev[(e * P) % N], tk, ":")
      kind = tk[1]; who = tk[2]
      t = 6 * 3600 + int(e * 518400 / N) + int(hsh(e, 1) * 1000)
      pid = 1400 + e * 3 + int(hsh(e, 2) * 3)
      port = 40000 + int(hsh(e, 3) * 25000)
      if (kind == "I") {
        src = bad[1 + int(hsh(e, 4) * nb)]
        printf "%s %s sshd[%d]: Failed password for invalid user %s from %s port %d ssh2\n", ts(t, 0), host, pid, who, src, port
      } else if (kind == "R") {
        src = bad[1 + int(hsh(e, 4) * nb)]
        printf "%s %s sshd[%d]: Failed password for root from %s port %d ssh2\n", ts(t, 0), host, pid, src, port
      } else if (kind == "V") {
        printf "%s %s sshd[%d]: Failed password for %s from %s port %d ssh2\n", ts(t, 0), host, pid, who, lip[who], port
      } else if (kind == "A") {
        printf "%s %s sshd[%d]: Accepted publickey for %s from %s port %d ssh2: ED25519 %s\n", ts(t, 0), host, pid, who, lip[who], port, fp[who]
        printf "%s %s sshd[%d]: pam_unix(sshd:session): session opened for user %s(uid=%d) by (uid=0)\n", ts(t, 0), host, pid, who, uid[who]
      } else {
        tty = "pts/" int(hsh(e, 5) * 2)
        printf "%s %s sudo:      %s : TTY=%s ; PWD=/home/%s ; USER=root ; COMMAND=%s\n", ts(t, 0), host, who, tty, who, cmd[1 + int(hsh(e, 6) * nc)]
        printf "%s %s sudo: pam_unix(sudo:session): session opened for user root(uid=0) by %s(uid=%d)\n", ts(t, 0), host, who, uid[who]
        printf "%s %s sudo: pam_unix(sudo:session): session closed for user root\n", ts(t, 1 + int(hsh(e, 7) * 20)), host
      }
    }
  }' > "$LAB_DIR/loglar/auth.log"
}

make_loglar() {
  say "loglar üretiliyor…"
  mkdir -p "$LAB_DIR/loglar"
  make_access_log
  make_auth_log
  touch -d "2026-12-07 23:59" "$LAB_DIR/loglar/access.log"
  touch -d "2026-12-06 23:59" "$LAB_DIR/loglar/auth.log"
}

# -----------------------------------------------------------------------------
# veri/
# -----------------------------------------------------------------------------

make_veri() {
  say "veri dosyaları hazırlanıyor…"
  mkdir -p "$LAB_DIR/veri"

  # personel.csv: 40 satır; muhasebe 12, depo 17, it 11
  awk 'BEGIN {
    split("Ayşe Mehmet Zeynep Can Elif Hasan Fatma Ali Emre Selin Burak Derya Murat Gül Oğuz Merve Kemal Esra Tolga Büşra", fn, " ")
    split("Yılmaz Kaya Demir Çelik Şahin Yıldız Öztürk Aydın Arslan Doğan Kılıç Aslan Çetin Koç Kurt Özdemir Polat Erdoğan Güneş Aksoy", sn, " ")
    split("İstanbul Ankara İzmir Bursa Antalya Konya Adana Trabzon", city, " ")
    print "id,ad,soyad,departman,sehir,maas"
    for (i = 1; i <= 40; i++) {
      p = (i * 13) % 40
      dept = (p < 12) ? "muhasebe" : ((p < 29) ? "depo" : "it")
      ad = fn[(i - 1) % 20 + 1]
      soyad = sn[((i - 1) * 7 + 3 + int((i - 1) / 20) * 5) % 20 + 1]
      sehir = city[(i * 3 + int(i / 5)) % 8 + 1]
      maas = 30000 + ((i * 7919 + 13) % 651) * 100
      printf "%d,%s,%s,%s,%s,%d\n", i, ad, soyad, dept, sehir, maas
    }
  }' > "$LAB_DIR/veri/personel.csv"

  # stok.csv: 30 satır, 4 ürünün adedi 0
  awk 'BEGIN {
    split("Palet Standart;Palet Euro;Koli Bandı 48mm;Streç Film 500mm;Barkod Yazıcı;El Terminali;" \
          "Forklift Aküsü;Karton Kutu S;Karton Kutu M;Karton Kutu L;Köpük Dolgu;Etiket Rulosu;" \
          "Termal Etiket;İş Eldiveni;Reflektif Yelek;Baret Sarı;Raf Konsolu;Palet Rafı;" \
          "Tartı Aleti;Çelik Çember;Çember Kıskacı;Hava Kabarcıklı Naylon;Kağıt Dolgu;" \
          "Yangın Tüpü;İlk Yardım Çantası;Mavi Konteyner;Yük Kayışı;Transpalet Tekeri;" \
          "Ofis Kağıdı A4;Toner Kartuşu", ur, ";")
    split("istanbul ankara izmir", dp, " ")
    print "urun_kodu,urun,adet,depo"
    for (i = 1; i <= 30; i++) {
      adet = 5 + (i * 7919 + 13) % 240
      if (i == 4 || i == 11 || i == 19 || i == 26) adet = 0
      printf "URN-%03d,%s,%d,%s\n", i, ur[i], adet, dp[(i * 7 + int(i / 10)) % 3 + 1]
    }
  }' > "$LAB_DIR/veri/stok.csv"
  touch -d "2026-12-04 09:10" "$LAB_DIR/veri/personel.csv" "$LAB_DIR/veri/stok.csv"
}

# -----------------------------------------------------------------------------
# notlar/
# -----------------------------------------------------------------------------

make_notlar() {
  say "notlar yazılıyor…"
  mkdir -p "$LAB_DIR/notlar"
  cat > "$LAB_DIR/notlar/beni-oku.txt" <<'EOF'
LINUX EĞİTİMİ LAB KLASÖRÜ
=========================

Bu klasördeki her şey alıştırma içindir. Silmekten, taşımaktan, bozmaktan
çekinmeyin; sistemde başka hiçbir şeye dokunulmaz.

Alt klasörler:
  indirilenler/  Mini Lab A: dağınık "İndirilenler" klasörü (karışık dosya türleri)
  arsiv/         Mini Lab B: <yil>-<departman>-<aciklama>.<uzanti> adlı arşiv dosyaları
  labirent/      Mini Lab C: iç içe klasörlerde kayıp dosya avı (ipucu.txt dosyalarını izleyin)
  fotograflar/   Mini Lab D: tarihe göre düzenlenecek fotoğraflar
  loglar/        access.log (web sunucusu) ve auth.log (giriş kayıtları): log dedektifi görevi
  veri/          personel.csv ve stok.csv: metin işleme görevleri
  notlar/        Bu dosya ve sizin kendi notlarınız
  bin/           kacak-baslat.sh (2. gün süreç görevi), ariza-olustur.sh ve ariza-kontrol.sh (3. gün)

Her şeyi sıfırlamak için kurulum betiğini yeniden çalıştırın:
  curl -fsSL https://raw.githubusercontent.com/<kullanici>/<repo>/main/lab-kur.sh | bash
ya da elinizde dosya varsa:
  bash lab-kur.sh

Eski lab klasörünüz silinmez; ~/lab.eski-TARİH-SAAT adıyla yana taşınır.
Gerekirse notlarınızı oradan geri alabilirsiniz.
EOF
  touch -d "2026-12-04 09:00" "$LAB_DIR/notlar/beni-oku.txt"
}

# -----------------------------------------------------------------------------
# bin/
# -----------------------------------------------------------------------------

make_bin_kacak() {
  cat > "$LAB_DIR/bin/kacak-baslat.sh" <<'KACAK_EOF'
#!/usr/bin/env bash
# 2. gün Görev 9: arka planda CPU yakan "gizemli-hesap" sürecini başlatır.
set -u
BIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$BIN_DIR/gizemli-hesap"

if [ ! -x "$SCRIPT" ]; then
  cat > "$SCRIPT" <<'GIZEMLI_EOF'
#!/bin/bash
# Sonsuz CPU döngüsü. SIGTERM gelince log yazıp temiz kapanır.
LAB_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$LAB_ROOT/loglar/gizemli-hesap.log"
mkdir -p "$(dirname "$LOG")"
trap 'echo "$(date "+%F %T") SIGTERM aldım, temiz kapanıyorum" >> "$LOG"; exit 0' TERM
i=1
# Döngü yalnızca bash yerleşik komutları kullanır; trap her turda çalışabilir.
# Güvenlik: unutulursa 3 saat sonra kendiliğinden kapanır.
while [ "$SECONDS" -lt 10800 ]; do
  i=$(( (i * 31 + 7) % 1000003 ))
done
echo "$(date "+%F %T") süre doldu, kendiliğinden kapanıyorum" >> "$LOG"
GIZEMLI_EOF
  chmod +x "$SCRIPT"
fi

nohup "$SCRIPT" >/dev/null 2>&1 &
disown 2>/dev/null || true
echo "Bir şey arka planda başladı… onu bulabilir misiniz?"
KACAK_EOF
  chmod +x "$LAB_DIR/bin/kacak-baslat.sh"
}

make_bin_ariza_olustur() {
  cat > "$LAB_DIR/bin/ariza-olustur.sh" <<'OLUSTUR_EOF'
#!/bin/bash
# 3. gün Arıza Avı: arızaları oluşturur.
#   sudo bash ~/lab/bin/ariza-olustur.sh            arızaları oluştur
#   sudo bash ~/lab/bin/ariza-olustur.sh --geri-al  eğitmen: her şeyi eski haline getir
set -u

STATE_DIR=/var/lib/linux-lab
BACKUP_DIR="$STATE_DIR/yedek"
MARKER="$STATE_DIR/arizalar-olusturuldu"
NGINX_CONF=/etc/nginx/sites-available/default
SHARED_DIR=/srv/ekip/muhasebe
BACKUP_SCRIPT=/usr/local/bin/yedekle.sh
TARGET_USER=hasan
BIG_DIR=/var/tmp/.cache-xyz
BIG_FILE="$BIG_DIR/.sistem-onbellek.bin"
KEEP_FREE_MB=400
MIN_FILL_MB=100

CREATED=0

require_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "Bu script root yetkisiyle çalışmalı. Şöyle çalıştırın: sudo bash $0"
    exit 1
  fi
}

skip_msg() {  # NEDEN GOREV
  echo "Bu arıza atlandı: $1, önce $2 görevini tamamlayın."
}

# 1. nginx yapılandırmasında noktalı virgül eksikliği
fault_nginx() {
  if ! command -v nginx >/dev/null 2>&1; then
    skip_msg "nginx kurulu değil" "web sunucusu (nginx kurulumu)"
    return 1
  fi
  if [ ! -f "$NGINX_CONF" ]; then
    skip_msg "$NGINX_CONF bulunamadı" "web sunucusu (nginx kurulumu)"
    return 1
  fi
  if ! grep -Eq '^[[:space:]]*(root|index|server_name)[[:space:]].*;[[:space:]]*$' "$NGINX_CONF"; then
    echo "Bu arıza atlandı: nginx yapılandırması beklenen biçimde değil."
    return 1
  fi
  cp -a "$NGINX_CONF" "$BACKUP_DIR/nginx-default.orig"
  if systemctl is-active --quiet nginx; then
    echo active > "$BACKUP_DIR/nginx.durum"
  else
    echo inactive > "$BACKUP_DIR/nginx.durum"
  fi
  local tmp
  tmp="$(mktemp)"
  awk 'BEGIN { done = 0 }
       !done && /^[ \t]*(root|index|server_name)[ \t].*;[ \t]*$/ { sub(/;[ \t]*$/, ""); done = 1 }
       { print }' "$NGINX_CONF" > "$tmp"
  cat "$tmp" > "$NGINX_CONF"
  rm -f "$tmp"
  systemctl restart nginx >/dev/null 2>&1 || true
  if nginx -t >/dev/null 2>&1; then
    # Bozulma etkili olmadı (örn. site etkin değil): geri al ve atla
    cp -a "$BACKUP_DIR/nginx-default.orig" "$NGINX_CONF"
    systemctl restart nginx >/dev/null 2>&1 || true
    echo "Bu arıza atlandı: nginx yapılandırması bozulamadı."
    return 1
  fi
  return 0
}

# 2. muhasebe klasörü sahibi ve izinleri
fault_muhasebe() {
  if [ ! -d "$SHARED_DIR" ]; then
    skip_msg "$SHARED_DIR yok" "ortak klasörler (muhasebe ekibi)"
    return 1
  fi
  stat -c '%U:%G %a' "$SHARED_DIR" > "$BACKUP_DIR/muhasebe.stat"
  chown root:root "$SHARED_DIR"
  chmod 755 "$SHARED_DIR"
  chmod g-s "$SHARED_DIR"   # sayısal chmod dizinlerde setgid bitini silmez
  return 0
}

# 3. hasan hesabı kilitli ve shell nologin
fault_hasan() {
  if ! id "$TARGET_USER" >/dev/null 2>&1; then
    skip_msg "$TARGET_USER kullanıcısı yok" "kullanıcı ve grup yönetimi (hasan hesabı)"
    return 1
  fi
  getent passwd "$TARGET_USER" | cut -d: -f7 > "$BACKUP_DIR/hasan.shell"
  passwd -S "$TARGET_USER" > "$BACKUP_DIR/hasan.passwd-durum" 2>/dev/null || true
  usermod -L "$TARGET_USER"
  usermod -s /usr/sbin/nologin "$TARGET_USER"
  return 0
}

# 4. yedekleme betiğinin çalıştırma izni
fault_yedek() {
  if [ ! -f "$BACKUP_SCRIPT" ]; then
    skip_msg "$BACKUP_SCRIPT yok" "yedekleme betiği (yedekle.sh)"
    return 1
  fi
  stat -c '%a' "$BACKUP_SCRIPT" > "$BACKUP_DIR/yedekle.mod"
  chmod -x "$BACKUP_SCRIPT"
  return 0
}

# 5. diski dolduran gizli büyük dosya
fault_disk() {
  local avail_bytes avail_mb fill_mb
  avail_bytes="$(df --output=avail -B1 /var/tmp 2>/dev/null | tail -n 1 | tr -d ' ')"
  case "$avail_bytes" in
    ''|*[!0-9]*) avail_bytes="$(( $(df -Pk /var/tmp | awk 'NR==2 {print $4}') * 1024 ))" ;;
  esac
  avail_mb=$(( avail_bytes / 1048576 ))
  fill_mb=$(( avail_mb - KEEP_FREE_MB ))
  if [ "$fill_mb" -lt "$MIN_FILL_MB" ]; then
    echo "Bu arıza atlandı: disk alanı bu arıza için yetersiz."
    return 1
  fi
  mkdir -p "$BIG_DIR"
  echo "$BIG_FILE" > "$BACKUP_DIR/disk.dosya"
  if ! fallocate -l "${fill_mb}M" "$BIG_FILE" 2>/dev/null; then
    rm -f "$BIG_FILE"
    local small_mb=$(( fill_mb < 1024 ? fill_mb : 1024 ))
    if ! dd if=/dev/zero of="$BIG_FILE" bs=1M count="$small_mb" status=none 2>/dev/null; then
      rm -f "$BIG_FILE"
      echo "Bu arıza atlandı: büyük dosya oluşturulamadı."
      return 1
    fi
  fi
  return 0
}

create_faults() {
  if [ -e "$MARKER" ]; then
    echo "Arızalar zaten oluşturulmuş. Tekrar çalıştırmayın."
    echo "Eğitmen: sıfırlamak için sudo bash $0 --geri-al"
    exit 1
  fi
  mkdir -p "$BACKUP_DIR"
  fault_nginx    && CREATED=$(( CREATED + 1 ))
  fault_muhasebe && CREATED=$(( CREATED + 1 ))
  fault_hasan    && CREATED=$(( CREATED + 1 ))
  fault_yedek    && CREATED=$(( CREATED + 1 ))
  fault_disk     && CREATED=$(( CREATED + 1 ))
  if [ "$CREATED" -gt 0 ]; then
    date '+%F %T' > "$MARKER"
  fi
  echo "$CREATED arıza oluşturuldu. Biletleri çözmeye başlayabilirsiniz."
}

restore_all() {
  echo "Arızalar geri alınıyor…"
  if [ -f "$BACKUP_DIR/nginx-default.orig" ]; then
    cp -a "$BACKUP_DIR/nginx-default.orig" "$NGINX_CONF"
    if nginx -t >/dev/null 2>&1; then
      if [ "$(cat "$BACKUP_DIR/nginx.durum" 2>/dev/null)" = "inactive" ]; then
        systemctl stop nginx >/dev/null 2>&1 || true
      else
        systemctl restart nginx >/dev/null 2>&1 || true
      fi
    fi
    echo "  nginx yapılandırması geri yüklendi."
  fi
  if [ -f "$BACKUP_DIR/muhasebe.stat" ] && [ -d "$SHARED_DIR" ]; then
    chown root:muhasebe "$SHARED_DIR"
    chmod 2770 "$SHARED_DIR"
    echo "  $SHARED_DIR: root:muhasebe 2770."
  fi
  if [ -f "$BACKUP_DIR/hasan.shell" ] && id "$TARGET_USER" >/dev/null 2>&1; then
    usermod -U "$TARGET_USER" 2>/dev/null || passwd -u -f "$TARGET_USER" >/dev/null 2>&1 || true
    usermod -s /bin/bash "$TARGET_USER"
    echo "  $TARGET_USER hesabı açıldı, shell /bin/bash."
  fi
  if [ -f "$BACKUP_DIR/yedekle.mod" ] && [ -f "$BACKUP_SCRIPT" ]; then
    chmod +x "$BACKUP_SCRIPT"
    echo "  $BACKUP_SCRIPT çalıştırılabilir yapıldı."
  fi
  if [ -e "$BIG_FILE" ]; then
    rm -f "$BIG_FILE"
    echo "  büyük dosya silindi."
  fi
  rmdir "$BIG_DIR" 2>/dev/null || true
  rm -f "$MARKER"
  rm -rf "$BACKUP_DIR"
  echo "Geri alma tamamlandı."
}

main() {
  require_root
  case "${1:-}" in
    --geri-al) restore_all ;;
    '')        create_faults ;;
    *)
      echo "Kullanım: sudo bash $0 [--geri-al]"
      exit 1
      ;;
  esac
}

main "$@"
OLUSTUR_EOF
}

make_bin_ariza_kontrol() {
  cat > "$LAB_DIR/bin/ariza-kontrol.sh" <<'KONTROL_EOF'
#!/bin/bash
# 3. gün Arıza Avı: her arızayı gerçek duruma bakarak kontrol eder.
#   sudo bash ~/lab/bin/ariza-kontrol.sh
set -u

NGINX_CONF=/etc/nginx/sites-available/default
SHARED_DIR=/srv/ekip/muhasebe
BACKUP_SCRIPT=/usr/local/bin/yedekle.sh
TARGET_USER=hasan
BIG_DIR=/var/tmp/.cache-xyz

if [ "$(id -u)" -ne 0 ]; then
  echo "Bu script root yetkisiyle çalışmalı. Şöyle çalıştırın: sudo bash $0"
  exit 1
fi

C_OK=""; C_BAD=""; C_SKIP=""; C_OFF=""
if [ -t 1 ]; then
  C_OK=$'\033[32m'; C_BAD=$'\033[31m'; C_SKIP=$'\033[33m'; C_OFF=$'\033[0m'
fi

# Her check_* fonksiyonu: 0 = TAMAM, 1 = SORUN, 2 = ATLANDI

check_web() {
  command -v nginx >/dev/null 2>&1 || return 2
  nginx -t >/dev/null 2>&1 || return 1
  systemctl is-active --quiet nginx || return 1
  local code
  code="$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' http://localhost 2>/dev/null)"
  [ "$code" = "200" ] || return 1
  return 0
}

check_muhasebe() {
  [ -d "$SHARED_DIR" ] || return 2
  [ "$(stat -c %G "$SHARED_DIR")" = "muhasebe" ] || return 1
  [ -g "$SHARED_DIR" ] || return 1
  local perm group_digit
  perm="$(stat -c %a "$SHARED_DIR")"
  group_digit="${perm: -2:1}"
  [ $(( group_digit & 2 )) -ne 0 ] || return 1
  if id ayse >/dev/null 2>&1; then
    runuser -u ayse -- test -w "$SHARED_DIR" || return 1
  fi
  return 0
}

check_hasan() {
  id "$TARGET_USER" >/dev/null 2>&1 || return 2
  local state shell
  state="$(passwd -S "$TARGET_USER" 2>/dev/null | awk '{print $2}')"
  [ "$state" != "L" ] || return 1
  shell="$(getent passwd "$TARGET_USER" | cut -d: -f7)"
  case "$shell" in
    *nologin|*/false|'') return 1 ;;
    /bin/bash|/usr/bin/bash) return 0 ;;
  esac
  grep -qxF "$shell" /etc/shells 2>/dev/null || return 1
  return 0
}

check_yedek() {
  [ -f "$BACKUP_SCRIPT" ] || return 2
  [ -x "$BACKUP_SCRIPT" ] || return 1
  return 0
}

check_disk() {
  if [ -d "$BIG_DIR" ] && find "$BIG_DIR" -type f -size +50M 2>/dev/null | grep -q .; then
    return 1
  fi
  local used
  used="$(df -P / | awk 'NR==2 {gsub("%", "", $5); print $5}')"
  [ "$used" -lt 90 ] || return 1
  return 0
}

print_row() {  # SIRA ETIKET FONKSIYON
  local rc
  "$3"
  rc=$?
  case "$rc" in
    0) printf '[%s] %s %s%s%s\n' "$1" "$2" "$C_OK" "TAMAM" "$C_OFF"; SOLVED=$(( SOLVED + 1 )); TOTAL=$(( TOTAL + 1 )) ;;
    1) printf '[%s] %s %s%s%s\n' "$1" "$2" "$C_BAD" "SORUN" "$C_OFF"; TOTAL=$(( TOTAL + 1 )) ;;
    *) printf '[%s] %s %s%s%s\n' "$1" "$2" "$C_SKIP" "ATLANDI" "$C_OFF"; SKIPPED=$(( SKIPPED + 1 )) ;;
  esac
}

main() {
  SOLVED=0; TOTAL=0; SKIPPED=0
  print_row 1 "Web sitesi ............" check_web
  print_row 2 "Muhasebe klasörü ......" check_muhasebe
  print_row 3 "Kullanıcı girişi ......" check_hasan
  print_row 4 "Yedekleme ............." check_yedek
  print_row 5 "Disk .................." check_disk
  if [ "$SKIPPED" -gt 0 ]; then
    echo "Sonuç: $SOLVED/$TOTAL çözüldü ($SKIPPED madde atlandı)"
  else
    echo "Sonuç: $SOLVED/$TOTAL çözüldü"
  fi
}

main "$@"
KONTROL_EOF
}

make_bin() {
  say "bin betikleri yazılıyor…"
  mkdir -p "$LAB_DIR/bin"
  make_bin_kacak
  make_bin_ariza_olustur
  make_bin_ariza_kontrol
  chmod +x "$LAB_DIR/bin/ariza-olustur.sh" "$LAB_DIR/bin/ariza-kontrol.sh"
  touch -d "2026-12-04 09:00" "$LAB_DIR/bin/"*.sh
}

# -----------------------------------------------------------------------------
# Özet
# -----------------------------------------------------------------------------

print_summary() {
  local d count dirs
  echo
  say "${C_OK}Lab hazır:${C_OFF} $LAB_DIR"
  echo
  printf '  %-16s %s\n' "klasör" "dosya sayısı"
  for d in indirilenler arsiv labirent fotograflar loglar veri notlar bin; do
    count=$(find "$LAB_DIR/$d" -type f | wc -l)
    printf '  %-16s %5d\n' "$d/" "$count"
  done
  dirs=$(find "$LAB_DIR/labirent" -mindepth 1 -type d | wc -l)
  echo
  printf '  labirent içinde %d klasör var.\n' "$dirs"
  printf '  loglar/access.log: %s satır, loglar/auth.log: %s satır\n' \
    "$(wc -l < "$LAB_DIR/loglar/access.log" | tr -d ' ')" \
    "$(wc -l < "$LAB_DIR/loglar/auth.log" | tr -d ' ')"
  echo
  say "Başlamak için:  cd $LAB_DIR && ls"
  say "Tanıtım için:   cat $LAB_DIR/notlar/beni-oku.txt"
}

main() {
  setup_colors
  say "Linux eğitimi lab ortamı kuruluyor: $LAB_DIR"
  prepare_target
  make_indirilenler
  make_arsiv
  make_labirent
  make_fotograflar
  make_loglar
  make_veri
  make_notlar
  make_bin
  print_summary
}

main "$@"
