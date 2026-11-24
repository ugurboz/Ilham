import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

export default defineConfig({
  plugins: [react()],
  // Ayet/hadis kütüphanesi uygulamayla aynı dosyalardan okunur (tek kaynak): Packages/ContentKit/…/Resources
  server: { fs: { allow: [".."] } },
  build: { sourcemap: false },
});
