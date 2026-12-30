/// Şikâyetlerin gideceği adres. Yayından önce DOLDURULMALI: boşken şikâyet düğmesi görünmez
/// ve App Store bu yüzden reddeder (Guideline 1.2).
const destekEposta = String.fromEnvironment('DESTEK');

const rehber = [
  ('Masana otur', 'Okulunu ve dersini yaz. Aynı anda çalışan biri karşına oturur. Adın görünmez, ikinize de rastgele birer rumuz verilir.'),
  ('Birlikte sessizce çalışın', 'Süre ikiniz için aynı işler. Çalışırken mesaj yok, yalnızca “Odaktayım” ya da “Az kaldı” gibi küçük işaretler var.'),
  ('Molada konuşun', 'Sohbet yalnızca molada, o da ikiniz istediyseniz açılır. Rahatsız olursan tek dokunuşla masadan kalkıp o kişiyi engelleyebilirsin.'),
];

const kurallar = [
  '18 yaşından büyük olmalısın.',
  'Hakaret, taciz, cinsel içerik, tehdit ve nefret söylemi yasaktır. Bunlara hiç hoşgörü gösterilmez.',
  'Telefon numarası, kullanıcı adı ve bağlantı paylaşma.',
  'Biri seni rahatsız ederse masadan kalk, engelle ve bize bildir. Bildirimlere 24 saat içinde bakılır.',
  'Tanışmaya karar verirseniz yalnızca kalabalık ve açık bir yerde buluşun.',
];

const gizlilik = [
  'Ad, e-posta ya da konum istemiyoruz. Yazdıkların yalnızca sunucunun geçici belleğinde durur; bir veritabanına ya da dosyaya kaydedilmez.',
  'Mesajlar en geç 10 dakika sonra silinir. Masa kapanırsa hemen silinir.',
  'Okulun, dersin, hedefin ve rumuzun masadan kalkınca hemen silinir. Masa kendiliğinden kapanırsa onlar da ipuçları da 10 dakika içinde silinir.',
  'Telefonunda yalnızca masana dönmeni sağlayan rastgele bir anahtar, kuralları kabul ettiğin bilgisi, beklerken başlattığın sayacın bitiş saati ve aynı ağdaki telefonları ayırt eden, her gün değişen rastgele bir kod tutulur. Reklam ve izleme yoktur.',
  'Her gün kaç kişinin masaya oturduğunu, 1 dakika beklediğini ve eşleştiğini sayıyoruz. Bu sayılarda okul, kişi ya da yazdığın bir şey yer almaz.',
  'Sunucu, Render şirketinin Almanya\'daki altyapısında çalışır. Render, IP adresin gibi bağlantı bilgilerini kendi kurallarına göre işleyebilir.',
];

const sinyaller = {
  'devam': ('Odaktayım', 'Odaklanmış çalışıyor'),
  'zor': ('Zorlanıyorum', 'Zorlanıyor ama masada'),
  'az': ('Az kaldı', 'Hedefine az kaldı'),
  'bitti': ('Hedefim bitti', 'Hedefini bitirdi'),
};

const cikartmalar = {
  'selam': ('👋', 'Selam!'),
  'kahve': ('☕', 'Kahve molası'),
  'kitap': ('📚', 'Kitaplara gömüldüm'),
  'beyin': ('🤯', 'Beynim yandı'),
  'dayan': ('💪', 'Dayan, az kaldı'),
  'uyku': ('😴', 'Uykum geldi'),
  'helal': ('👏', 'Helal olsun'),
  'basardik': ('🎉', 'Başardık!'),
};

const ipucuOnerileri = [
  'Elimde ters tuttuğum bir defter var',
  'Kalemimi kulağımın arkasına taktım',
  'Elimde kapağı açık bir kalem var',
  'Elimde bir silgi tutuyorum',
  'Elimde ikiye katlanmış boş bir kâğıt var',
  'Çantam sağ omzumda',
  'Kulaklığım boynumda',
  'Elimde bir su şişesi var',
  'Kitabımı göğsüme yasladım',
  'Kolumda bir lastik toka var',
];
