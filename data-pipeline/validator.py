import datetime

def validate_timetable(timetable: dict) -> bool:
    """
    Doğrulama: 
    1. İstenilen alanlar var mı?
    2. Vakitler sırayla mı? (imsak < gunes < ogle < ikindi < aksam < yatsi)
    3. Gün sayısı 30 civarı mı (en az 25 gün olmalı)
    """
    if "districtId" not in timetable or "days" not in timetable:
        return False
        
    days = timetable["days"]
    if len(days) < 25:
        return False
        
    for day in days:
        try:
            # HH:mm format conversion
            def p(t): return datetime.datetime.strptime(t, "%H:%M").time()
            
            times = [p(day["imsak"]), p(day["gunes"]), p(day["ogle"]), 
                     p(day["ikindi"]), p(day["aksam"]), p(day["yatsi"])]
            
            # Sorted check
            if times != sorted(times):
                return False
        except Exception:
            return False
            
    return True

def compare_timetables(old_table, new_table, max_diff_minutes=0) -> list:
    """
    İki tabloyu gün gün karşılaştırır, farkları (tarih, vakit, fark dk) döner.
    0 dk (birebir aynı olma) kuralı için.
    """
    diffs = []
    old_days = {d["date"]: d for d in old_table["days"]}
    
    for new_day in new_table["days"]:
        date_str = new_day["date"]
        if date_str in old_days:
            old_day = old_days[date_str]
            for v in ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"]:
                try:
                    t1 = datetime.datetime.strptime(old_day[v], "%H:%M")
                    t2 = datetime.datetime.strptime(new_day[v], "%H:%M")
                    diff = abs((t1 - t2).total_seconds() / 60.0)
                    if diff > max_diff_minutes:
                        diffs.append(f"{date_str} {v}: {old_day[v]} -> {new_day[v]} ({diff}dk fark)")
                except Exception:
                    diffs.append(f"Parse error {date_str}")
    return diffs
