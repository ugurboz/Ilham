// Uygulamaya gömülü ayet/hadis kütüphanesi: panel aynı dosyaları kullanır (tek kaynak). İlk aramada yüklenir.

export interface LibraryItem {
  id: string;
  kind: "verse" | "hadith";
  arabic: string | null;
  turkish: string;
  reference: string;
  attribution: string;
}

let cache: LibraryItem[] | undefined;

export async function loadLibrary(): Promise<LibraryItem[]> {
  if (cache) return cache;
  const [verses, hadiths] = await Promise.all([
    import("../../Packages/ContentKit/Sources/ContentKit/Resources/verses.json"),
    import("../../Packages/ContentKit/Sources/ContentKit/Resources/hadiths.json"),
  ]);
  cache = [...(verses.default.items as LibraryItem[]), ...(hadiths.default.items as LibraryItem[])];
  return cache;
}

/** Türkçe büyük/küçük harf ve şapka duyarsız arama (uygulamadaki ContentSearch gibi). */
export function normalize(text: string): string {
  return text
    .toLocaleLowerCase("tr-TR")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/ı/g, "i");
}

export function search(items: LibraryItem[], query: string, limit = 30): LibraryItem[] {
  const terms = normalize(query).split(/\s+/).filter(Boolean);
  if (terms.length === 0) return [];
  return items
    .filter((item) => {
      const haystack = normalize(`${item.turkish} ${item.reference}`);
      return terms.every((term) => haystack.includes(term));
    })
    .slice(0, limit);
}
