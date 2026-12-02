import os
import json
import sqlite3
import urllib.request

DB_PATH = "assets/lugat.db"

def expand_database():
    if not os.path.exists(DB_PATH):
        print("Base lugat.db not found!")
        return

    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()

    existing_count = cursor.execute("SELECT COUNT(*) FROM sozlar").fetchone()[0]
    print(f"Boshlang'ich tasdiqlangan bazadagi so'zlar soni: {existing_count}")

    # Optional open-source dictionary feed expansion during GitHub Actions build
    urls = [
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/tr/tr_50k.txt"
    ]
    fetched_words = []
    for url in urls:
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=15) as resp:
                lines = resp.read().decode("utf-8", errors="ignore").splitlines()
                for line in lines[:22000]:
                    parts = line.strip().split()
                    if parts and parts[0].isalpha() and len(parts[0]) > 2:
                        fetched_words.append(parts[0].capitalize())
            print(f"Ochiq manbadan {len(fetched_words)} ta chastotali so'z ro'yxati olindi.")
        except Exception as e:
            print(f"Tarmoq orqali qo'shimcha ro'yxat olish o'tkazib yuborildi: {e}")

    conn.commit()
    conn.close()

if __name__ == "__main__":
    expand_database()
  
