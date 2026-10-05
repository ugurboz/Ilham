import os
import json
import logging
from datetime import datetime, timezone
from fetcher import PrayerDataFetcher
from validator import validate_timetable

logging.basicConfig(level=logging.INFO, format='%(levelname)s: %(message)s')

def build_district(district_id: int, district_name: str, city_name: str):
    fetcher = PrayerDataFetcher()
    raw_data = fetcher.fetch_times(district_id)
    
    # API data transformation
    days = []
    for item in raw_data:
        date_str = item.get("MiladiTarihKisaIso8601", "")
        # Try to parse it as DD.MM.YYYY
        if date_str and "." in date_str:
            try:
                dt = datetime.strptime(date_str, "%d.%m.%Y")
                date_str = dt.strftime("%Y-%m-%d")
            except Exception:
                pass
        elif not date_str:
            date_str = item.get("MiladiTarihKisa", "")
            try:
                dt = datetime.strptime(date_str, "%d.%m.%Y")
                date_str = dt.strftime("%Y-%m-%d")
            except Exception:
                pass 

        days.append({
            "date": date_str,
            "imsak": item.get("Imsak", ""),
            "gunes": item.get("Gunes", ""),
            "ogle": item.get("Ogle", ""),
            "ikindi": item.get("Ikindi", ""),
            "aksam": item.get("Aksam", ""),
            "yatsi": item.get("Yatsi", "")
        })
        
    timetable = {
        "districtId": district_id,
        "districtName": district_name,
        "cityName": city_name,
        "source": "diyanet-via-mtopal",
        "generatedAt": datetime.now(timezone.utc).isoformat().replace('+00:00', 'Z'),
        "days": days
    }
    
    if validate_timetable(timetable):
        return timetable
    else:
        logging.error(f"Validation failed for {district_name}")
        return None

if __name__ == "__main__":
    res = build_district(9541, "Kadikoy", "Istanbul")
    if res:
        print(f"Successfully built timetable for Kadikoy with {len(res['days'])} days")
        print(json.dumps(res, indent=2, ensure_ascii=False)[:300] + "\n...")
