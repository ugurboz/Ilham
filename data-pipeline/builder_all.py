import os
import json
import logging
from fetcher import PrayerDataFetcher
from builder import build_district

logging.basicConfig(level=logging.INFO, format='%(levelname)s: %(message)s')

def main():
    fetcher = PrayerDataFetcher()
    out_dir = "out"
    os.makedirs(out_dir, exist_ok=True)
    
    # 1. Ulkeleri cek (Türkiye = 2)
    logging.info("Fetching countries...")
    countries = fetcher.fetch_countries()
    turkey = next((c for c in countries if c["UlkeID"] == "2"), None)
    if not turkey:
        logging.error("Turkey not found in countries list")
        return
        
    # 2. Sehirleri cek
    logging.info("Fetching cities...")
    cities = fetcher.fetch_cities(2)
    
    # 3. Her sehir icin ilceleri cek ve dosyalari olustur
    district_list = []
    
    # Geliştirme/test sırasında tüm Türkiye'yi çekmek uzun sürer, 
    # CI'da hepsi çalışacak. Hata toleransı eklendi.
    for city in cities:
        city_id = int(city["SehirID"])
        city_name = city["SehirAdi"]
        logging.info(f"Processing city: {city_name}")
        
        try:
            districts = fetcher.fetch_districts(city_id)
            for d in districts:
                dist_id = int(d["IlceID"])
                dist_name = d["IlceAdi"]
                
                # Listeye ekle (App icinde sehir-ilce secimi icin kullanilacak)
                district_list.append({
                    "id": dist_id,
                    "name": dist_name,
                    "city": city_name
                })
                
                # Vakitleri cek ve kaydet
                timetable = build_district(dist_id, dist_name, city_name)
                if timetable:
                    file_path = os.path.join(out_dir, f"{dist_id}.json")
                    with open(file_path, "w", encoding="utf-8") as f:
                        json.dump(timetable, f, ensure_ascii=False)
        except Exception as e:
            logging.error(f"Error processing city {city_name}: {e}")
            
    # Ilce listesini kaydet
    with open(os.path.join(out_dir, "districts.json"), "w", encoding="utf-8") as f:
        json.dump(district_list, f, ensure_ascii=False)
        
    logging.info(f"Done. Processed {len(district_list)} districts.")

if __name__ == "__main__":
    main()
