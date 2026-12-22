import json
import sqlite3
import subprocess
import sys
from pathlib import Path

root = Path(sys.argv[1]).resolve()
revision = subprocess.check_output(["git", "-C", root, "rev-parse", "HEAD"], text=True).strip()
source = root / "dict-en-vi"
output = Path(__file__).resolve().parents[1] / "LexiFlow" / "Resources"
target = output / "Dictionary.sqlite"
temporary = target.with_suffix(".tmp")
temporary.unlink(missing_ok=True)
db = sqlite3.connect(temporary)
db.executescript("""
CREATE TABLE words(id INTEGER PRIMARY KEY, lemma TEXT, pos TEXT, ipa TEXT, meanings TEXT, definitions TEXT);
CREATE TABLE forms(term TEXT, rank INTEGER, word INTEGER, PRIMARY KEY(term, rank, word)) WITHOUT ROWID;
""")

def normalize(value):
    return " ".join(value.lower().replace("’", "'").split())

for part in sorted((source / "data/entries").glob("*.jsonl")):
    for line in part.open(encoding="utf8"):
        if not line.strip():
            continue
        row = json.loads(line)
        lemma = row["headword"]
        senses = row.get("senses_vi") or []
        glosses = row.get("gloss_en") or []
        assert all(isinstance(x, str) for x in senses + glosses)
        record = db.execute("INSERT INTO words VALUES(NULL,?,?,?,?,?)", (
            lemma, row["pos"], row.get("pron") or "", json.dumps(senses, ensure_ascii=False),
            json.dumps(glosses, ensure_ascii=False))).lastrowid
        for form in sorted(set([lemma] + (row.get("inflections") or []))):
            key = normalize(form)
            if key:
                db.execute("INSERT OR IGNORE INTO forms VALUES(?,?,?)", (key, int(key != normalize(lemma)), record))
db.commit()
db.execute("VACUUM")
assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)
assert db.execute("SELECT count(*) FROM words WHERE lemma='jellyfish' AND meanings LIKE '%sứa%'").fetchone()[0]
db.close()
temporary.replace(target)
credits = """Dữ liệu từ điển: Từ điển Anh–Việt thichhoc.com (thichhoc-dict),
giấy phép CC BY-SA 4.0.
https://github.com/thichhoc-org/thichhoc-dict
Nguồn gốc: WordNet 3.1 (Princeton), CMUdict (CMU), Wiktionary.
Đã chỉnh sửa dữ liệu. LexiFlow chọn trường, tạo chỉ mục từ và chuyển sang SQLite.
https://creativecommons.org/licenses/by-sa/4.0/
"""
(output / "DictionaryCredits.txt").write_text(credits + revision + "\n\n" + (source / "LICENSE-DATA").read_text())
