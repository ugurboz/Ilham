import requests
import json
import logging
from datetime import datetime

logging.basicConfig(level=logging.INFO, format='%(levelname)s: %(message)s')

class PrayerDataFetcher:
    def __init__(self, base_url="https://namazvakti.mtopal.dev"):
        self.base_url = base_url
        self.session = requests.Session()
        self.session.headers.update({"User-Agent": "IlhamAppDataPipeline/1.0"})
        
    def fetch_countries(self):
        url = f"{self.base_url}/ulkeler"
        resp = self.session.get(url, timeout=10)
        resp.raise_for_status()
        return resp.json()

    def fetch_cities(self, country_id):
        url = f"{self.base_url}/sehirler/{country_id}"
        resp = self.session.get(url, timeout=10)
        resp.raise_for_status()
        return resp.json()

    def fetch_districts(self, city_id):
        url = f"{self.base_url}/ilceler/{city_id}"
        resp = self.session.get(url, timeout=10)
        resp.raise_for_status()
        return resp.json()
        
    def fetch_times(self, district_id):
        url = f"{self.base_url}/vakitler/{district_id}"
        resp = self.session.get(url, timeout=10)
        resp.raise_for_status()
        return resp.json()

if __name__ == "__main__":
    # Test as main
    fetcher = PrayerDataFetcher()
    countries = fetcher.fetch_countries()
    print(f"Fetched {len(countries)} countries. ID 2 is: {[c for c in countries if c['UlkeID'] == '2']}")
    
    cities = fetcher.fetch_cities(2)
    print(f"Fetched {len(cities)} cities for country 2. Adana is: {[c for c in cities if c['SehirAdi'] == 'ADANA']}")
