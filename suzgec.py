"""Küfür, tehdit ve cinsel içerik süzgeci.

Kelime listesiyle çalışır: açık olanı durdurur, her şeyi yakalayamaz. Kaçanlar için şikâyet düğmesi var.
Günlük sözcüklere takılmamaya dikkat eder: "sık sık", "sıkıldım", "götür", "seksen", "HCl(aq)" geçer.
"""
import re
import unicodedata

# Türkçe harfleri sadeleştirilmiş metinde aranır (ı->i, ö->o, ş->s ...)
SADE = re.compile(r"""\b(?:
    amk|amq|aq|amina\s?(?:k\w*|sok\w*)|amcik\w*|amini\s(?:s|y)\w*
  | orospu\w*|orosbu\w*|oruspu\w*|pezeven\w*|gavat\w*|kahpe\w*|surtuk\w*|kaltak\w*|kancik\w*|fahise\w*
  | yavsak\w*|serefsiz\w*|ibne\w*|pust|pustlar\w*|pic\s?kurusu\w*
  | yarrak\w*|yarrag\w*|yarak|dalyarak\w*|tasak\w*|gotveren\w*|gotlek\w*|gotun[ue]\s(?:s|k)\w*
  | anan\w*\ssik\w*|ananis\w*|sulaleni\ss\w*
  | fuck\w*|motherfuck\w*|bitch\w*|nigg(?:er|a)\w*|whore\w*|slut\w*|cunt\w*|pussy
  | porno\w*|seks|seksi|seksisin|sexting|sexy|sevisel\w*|sevismek\sister\w*|nudes?
  | (?:ciplak|seksi)\s(?:foto|resim|resm|video|poz)\w*
  | tecavuz\sed\w*
  | (?:seni|sizi|onu|anani|babani|aileni|hepinizi)\s(?:\w+\s){0,3}
      (?:oldur(?:urum|uruz|ecegim|ecegiz|ecem|cem|ucem|eyim)|gebert\w*|bicakla\w*)
  | geber|gebersin\w*|gebertirim|gebertecegim|kendini\s(?:oldur|as)(?:sene)?|intihar\set(?:sene)?
)\b""", re.X)
# ı/i, ö/o ve ç/c ayrımının anlamı değiştirdiği sözcükler harfi harfine aranır
TURKCE = re.compile(r"""\b(?:
    (?<!sik\s)sik(?!\ssik)|sikis|sikisme\w*|sikis(?:elim|ek)|siktir\w*|sikt[iı][gğ][iı]m\w*
  | siker(?:im|iz|ler|sin)?|sikey\w*|sikec\w*|sikic(?:em|ez|ek)\w*|sikim(?:i|in|e|de)?|siktimin\w*
  | göt(?:ü|üm|ün|üne|ünü|ler|lek\w*|oş|veren\w*)?|piç(?:ler|lik|i|in|sin|siniz)?|o\s?ç|oçlar\w*|puşt\w*
)\b""", re.X)

SADELESTIR = str.maketrans("ıçğöşüâîû", "icgosuaiu")
RAKAM_HARF = str.maketrans("013457@$", "oieastas")


def _kucuk(metin):
    metin = unicodedata.normalize("NFKC", metin).replace("İ", "i").replace("I", "i").lower()
    # Araya sokulan görünmez karakterler sözcüğü bölmesin
    return "".join(c for c in metin if unicodedata.category(c) not in ("Cf", "Me", "Mn"))


def _bicimler(metin):
    """Metnin kendisi ve sık kullanılan kaçamak yazımların açılmış hâlleri."""
    metin = re.sub(r"\(aq\)", " ", _kucuk(metin))          # kimyada sulu çözelti
    # 0r0spu -> orospu; yalnızca harf de içeren sözcüklerde
    rakamsiz = re.sub(r"[\w@$]+", lambda m: m[0].translate(RAKAM_HARF)
                      if sum(c.isalpha() for c in m[0]) >= 2 else m[0], metin)
    for m in {metin, rakamsiz}:
        m = re.sub(r"(\w)\1{2,}", r"\1", m)                # siktiiir -> siktir
        yield " ".join(re.sub(r"[\W_]+", " ", m).split())
        # o r o s p u, s.i.k.t.i.r -> birleşik
        birlesik = re.sub(r"(?<!\w)(?:[^\W\d_][\W_]+){2,}[^\W\d_](?!\w)", lambda x: re.sub(r"[\W_]+", "", x[0]), m)
        yield " ".join(re.sub(r"[\W_]+", " ", birlesik).split())


def kotu_soz_var(metin):
    return any(TURKCE.search(m) or SADE.search(m.translate(SADELESTIR)) for m in _bicimler(metin))
