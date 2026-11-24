// Zaman: panel her şeyi İstanbul saatiyle gösterir/alır, veritabanına UTC yazar.
// Türkiye 2016'dan beri yaz saati uygulamıyor (sabit UTC+3); yine de çevirme Intl ile yapılır ki kural değişirse
// tek yer düzelsin.

export const ISTANBUL = "Europe/Istanbul";

/** <input type="datetime-local"> değeri ("2026-12-01T14:30") → UTC Date (İstanbul saati olarak yorumlanır). */
export function fromIstanbulInput(value: string): Date {
  const match = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(value);
  if (!match) throw new Error(`Geçersiz tarih: ${value}`);
  const [, y, mo, d, h, mi] = match.map(Number) as [number, number, number, number, number, number];
  // Önce UTC sanıp İstanbul ofsetini çıkar (ofset o anın ofseti).
  const guess = Date.UTC(y, mo - 1, d, h, mi);
  return new Date(guess - istanbulOffsetMinutes(new Date(guess)) * 60_000);
}

/** UTC Date → <input type="datetime-local"> değeri (İstanbul saati). */
export function toIstanbulInput(date: Date): string {
  const p = istanbulParts(date);
  return `${p.year}-${p.month}-${p.day}T${p.hour}:${p.minute}`;
}

/** "1 Aralık Pzt 14:30" gibi okunur biçim. */
export function formatIstanbul(date: Date): string {
  return new Intl.DateTimeFormat("tr-TR", {
    timeZone: ISTANBUL, day: "numeric", month: "long", weekday: "short", hour: "2-digit", minute: "2-digit",
  }).format(date);
}

export function istanbulHour(date: Date): number {
  return Number(istanbulParts(date).hour);
}

export interface Window {
  startsAt: Date;
  endsAt: Date;
}

export type Preset = "todayAllDay" | "next24h" | "friday";

/** Panel ön ayarları: "Bugün gün boyu", "Şu andan 24 saat", "Cuma günü" (bugün cumaysa bugün). */
export function presetWindow(preset: Preset, now: Date): Window {
  switch (preset) {
    case "todayAllDay": {
      const start = istanbulMidnight(now);
      return { startsAt: now, endsAt: new Date(start.getTime() + 86_400_000) };
    }
    case "next24h":
      return { startsAt: now, endsAt: new Date(now.getTime() + 86_400_000) };
    case "friday": {
      const weekday = istanbulWeekday(now); // 0 = pazar
      const daysAhead = (5 - weekday + 7) % 7;
      const start = new Date(istanbulMidnight(now).getTime() + daysAhead * 86_400_000);
      return { startsAt: daysAhead === 0 ? now : start, endsAt: new Date(start.getTime() + 86_400_000) };
    }
  }
}

/** Push 23:00–07:00 arasına denk geliyor mu (veritabanı da reddeder; panel önceden uyarır). */
export function isQuietHour(date: Date): boolean {
  const hour = istanbulHour(date);
  return hour >= 23 || hour < 7;
}

function istanbulMidnight(date: Date): Date {
  const p = istanbulParts(date);
  return fromIstanbulInput(`${p.year}-${p.month}-${p.day}T00:00`);
}

function istanbulWeekday(date: Date): number {
  const name = new Intl.DateTimeFormat("en-US", { timeZone: ISTANBUL, weekday: "short" }).format(date);
  return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(name);
}

function istanbulOffsetMinutes(date: Date): number {
  const p = istanbulParts(date);
  const asUtc = Date.UTC(Number(p.year), Number(p.month) - 1, Number(p.day), Number(p.hour), Number(p.minute));
  return Math.round((asUtc - Math.floor(date.getTime() / 60_000) * 60_000) / 60_000);
}

function istanbulParts(date: Date): Record<"year" | "month" | "day" | "hour" | "minute", string> {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: ISTANBUL, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(date);
  const get = (type: Intl.DateTimeFormatPartTypes) => parts.find((part) => part.type === type)?.value ?? "00";
  return { year: get("year"), month: get("month"), day: get("day"), hour: get("hour"), minute: get("minute") };
}
