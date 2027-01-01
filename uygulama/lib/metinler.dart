const rehber = [
  ('Masana otur', 'Okulunu ve dersini yaz. Aynı anda çalışan biri karşına oturur. Adın görünmez, ikinize de rastgele birer rumuz verilir.'),
  ('Birlikte sessizce çalışın', 'Süre ikiniz için aynı işler. Çalışırken mesaj yok, yalnızca “Odaktayım” ya da “Az kaldı” gibi küçük işaretler var.'),
  ('Molada konuşun', 'Sohbet yalnızca molada, o da ikiniz istediyseniz açılır. Rahatsız olursan masadan kalkıp o kişiyi engelleyebilir ve şikâyet edebilirsin.'),
];

const kurallar = [
  '18 yaşından büyük olmalısın.',
  'Hakaret, taciz, cinsel içerik, tehdit ve nefret söylemi yasaktır. Bunlara hiç hoşgörü gösterilmez.',
  'Çocukların cinsel istismarı ve sömürüsü kesinlikle yasaktır. Öğrenirsek yetkili makamlara bildiririz.',
  'Telefon numarası, kullanıcı adı ve bağlantı paylaşma.',
  'Biri seni rahatsız ederse engelle ya da şikâyet et. Şikâyetler incelenir, kuralları çiğneyen telefon uzaklaştırılabilir.',
  'Tanışmaya karar verirseniz yalnızca kalabalık ve açık bir yerde buluşun.',
];

const gizlilik = [
  'Ad, e-posta ya da konum istemiyoruz. Yazdıkların yalnızca sunucunun geçici belleğinde durur; bir veritabanına ya da dosyaya kaydedilmez.',
  'Mesajlar gönderildikten en geç 10 dakika sonra silinir. Masa kapanınca ekrandan hemen kalkar.',
  'Okulun, dersin, hedefin, rumuzun ve ipucun masa kapandıktan en geç 10 dakika sonra silinir.',
  'Biri seni şikâyet ederse o masada yazdıkların incelenmek üzere sunucu kaydına geçer. Başka hiçbir durumda yazdıkların kaydedilmez.',
  'Telefonunda yalnızca masana dönmeni sağlayan rastgele bir anahtar, kuralları kabul ettiğin ve bildirim iznini sorduğumuz bilgisi, beklerken başlattığın sayacın bitiş saati, engellediklerinin kodları ve iki rastgele kod tutulur: biri engellemeyi kalıcı yapar, her gün değişen öbürü aynı ağdaki telefonları ayırt eder. Reklam ve izleme yoktur.',
  'Her gün kaç kişinin masaya oturduğunu, 1 dakika beklediğini ve eşleştiğini sayıyoruz. Bu sayılarda okul, kişi ya da yazdığın bir şey yer almaz.',
  'Sunucu, Render şirketinin Almanya\'daki altyapısında çalışır. Render, IP adresin gibi bağlantı bilgilerini kendi kurallarına göre işleyebilir.',
];

const destekAdresi = 'karsisandalye@gmail.com';

const iletisim = [
  'Sorun, önerin ya da bilgilerinin silinmesiyle ilgili isteğin için bize yaz.',
  'Seni rahatsız eden biri hâlâ masandaysa önce “Şikâyet et ya da engelle” düğmesini kullan: masada yazdıkları ancak o zaman bize ulaşır.',
  'Tehlikede olduğunu düşünüyorsan bizi bekleme, 112\'yi ara.',
];

const silmeUyarisi =
    'Kural onayın, engellediklerinin listesi, sayacın ve rastgele kodların bu telefondan silinir. Engellediğin kişilerle yeniden eşleşebilirsin. '
    'Masadaki bilgilerin sunucudan zaten en geç 10 dakikada silinir. Şikâyet kayıtları 7 ile 30 gün, uzaklaştırılan telefonların kodu engel sürdükçe kalır.';

const sikayetNedenleri = {
  'hakaret': 'Hakaret ya da taciz',
  'cinsel': 'Cinsel içerik',
  'tehdit': 'Tehdit ya da tehlike',
  'yas': '18 yaşından küçük görünüyor',
  'diger': 'Başka bir şey',
};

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
