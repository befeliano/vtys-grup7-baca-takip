"""Word raporlarını donustur.rapor_oku ile okuyup JSON olarak yazar.

Tarayıcıdaki ayrıştırıcının (web/js/lib/word-oku.js) bu araçla aynı sonucu verdiğini denetlemek için kullanılır
(supabase/tests/aktarim_word_docx.test.mjs). Excel yazılmadığı için openpyxl gerekmez.

Kullanım:
    python json_cikti.py rapor1.docx rapor2.docx ...   (çıktı: standart çıktıya JSON)
"""
import json
import sys
import types
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

# donustur.py openpyxl'i modül başında içe aktarır; burada Excel yazılmadığından yoksa boş bir yer tutucu yeterli.
try:
    import openpyxl  # noqa: F401
except ImportError:
    for ad in ("openpyxl", "openpyxl.styles", "openpyxl.utils"):
        sys.modules[ad] = types.ModuleType(ad)
    sys.modules["openpyxl"].Workbook = None
    sys.modules["openpyxl.styles"].Font = None
    sys.modules["openpyxl.utils"].get_column_letter = None

import donustur  # noqa: E402


def main(yollar):
    sonuc = []
    for yol in yollar:
        try:
            satir, uyarilar = donustur.rapor_oku(yol)
            sonuc.append({"dosya": Path(yol).name, "satir": satir, "uyarilar": uyarilar})
        except Exception as hata:            # donustur.main ile aynı: dosya "Hatalar" listesine düşer
            sonuc.append({"dosya": Path(yol).name, "hata": type(hata).__name__})
    sys.stdout.reconfigure(encoding="utf-8")
    print(json.dumps(sonuc, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main(sys.argv[1:])
