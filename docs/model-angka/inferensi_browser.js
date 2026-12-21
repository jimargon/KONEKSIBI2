// Inferensi model angka 0-9 BISINDO v2 + BUKAN_ISYARAT di browser.
// Ambang per kelas: 1 dan 3 lebih rendah (0,35/0,05), lain 0,5/0,10.
// Masukan: maks 2 tangan x 21 titik {x,y} MediaPipe HandLandmarker,
// urut kiri-ke-kanan (x pergelangan). Keluaran prediksiAngka():
// {label, skor, margin, diterima}. Angka hanya boleh tampil bila
// diterima=true pada 2 prediksi berurutan dengan label sama.
// Orientasi jari dipertahankan: 3 tegak beda E mendatar (E masuk
// BUKAN_ISYARAT). Posisi relatif dua tangan dipertahankan (6-9).
export function buatFiturAngka(tangan, ada) {
  const F = [];
  const hadir = [];
  for (let h = 0; h < 2; h++) if (ada[h] && tangan[h]) hadir.push(h);
  if (!hadir.length) return new Array(2 * (42 + 1 + 8) + 2).fill(0);
  const jepit = (v, m) => Math.max(-m, Math.min(m, v));
  const wrists = hadir.map(h => tangan[h][0]);
  const center = {
    x: wrists.reduce((s, w) => s + w.x, 0) / wrists.length,
    y: wrists.reduce((s, w) => s + w.y, 0) / wrists.length,
  };
  const palms = hadir.map(h => Math.hypot(tangan[h][9].x - tangan[h][0].x,
                                           tangan[h][9].y - tangan[h][0].y));
  const scale = Math.max(palms.reduce((s, v) => s + v, 0) / palms.length, 1e-4);
  for (let h = 0; h < 2; h++) {
    if (!ada[h] || !tangan[h]) { for (let i = 0; i < 42 + 1 + 8; i++) F.push(0); continue; }
    const t = tangan[h];
    for (let i = 0; i < 21; i++) {
      F.push(jepit((t[i].x - center.x) / scale, 4));
      F.push(jepit((t[i].y - center.y) / scale, 4));
    }
    F.push(1);
    const palm = Math.max(palms[hadir.indexOf(h)], 1e-4);
    const p = t.map(q => ({ x: (q.x - t[0].x) / palm, y: (q.y - t[0].y) / palm }));
    const cosSudut = (mcp, pip, tip) => {
      const v1 = { x: p[pip].x - p[mcp].x, y: p[pip].y - p[mcp].y };
      const v2 = { x: p[tip].x - p[pip].x, y: p[tip].y - p[pip].y };
      const n = Math.hypot(v1.x, v1.y) * Math.hypot(v2.x, v2.y);
      return n > 1e-6 ? (v1.x * v2.x + v1.y * v2.y) / n : 0;
    };
    F.push(cosSudut(5, 6, 8), cosSudut(9, 10, 12), cosSudut(13, 14, 16), cosSudut(17, 18, 20));
    F.push(jepit(p[12].x - p[9].x, 2), jepit(p[12].y - p[9].y, 2));
    F.push(Math.min(Math.hypot(p[4].x - p[8].x, p[4].y - p[8].y), 3));
    const va = { x: p[8].x - p[5].x, y: p[8].y - p[5].y };
    const vb = { x: p[12].x - p[9].x, y: p[12].y - p[9].y };
    const n = Math.hypot(va.x, va.y) * Math.hypot(vb.x, vb.y);
    F.push(n > 1e-6 ? (va.x * vb.x + va.y * vb.y) / n : 0);
  }
  F.push(hadir.length / 2);
  F.push(hadir.length === 2
    ? jepit(Math.hypot(wrists[1].x - wrists[0].x, wrists[1].y - wrists[0].y) / scale, 4)
    : 0);
  return F;
}

function bobot(lapis) {
  if (lapis._W) return lapis._W;
  const mentah = atob(lapis.W_int8_base64);
  const W = new Float32Array(mentah.length);
  for (let i = 0; i < mentah.length; i++) {
    let v = mentah.charCodeAt(i); if (v > 127) v -= 256;
    W[i] = v * lapis.skala;
  }
  lapis._W = W; return W;
}

function probaSatu(model, F) {
  let x = F;
  model.layers.forEach((lapis, li) => {
    const W = bobot(lapis), [rows, cols] = lapis.bentuk;
    const out = new Array(cols).fill(0);
    for (let j = 0; j < cols; j++) {
      let s = lapis.b[j];
      for (let i = 0; i < rows; i++) s += x[i] * W[i * cols + j];
      out[j] = li < model.layers.length - 1 ? Math.max(0, s) : s;
    }
    x = out;
  });
  const m = Math.max(...x);
  const e = x.map(v => Math.exp(v - m));
  const total = e.reduce((s, v) => s + v, 0);
  return e.map(v => v / total);
}

export function prediksiAngka(model, tangan, ada) {
  const F = buatFiturAngka(tangan, ada);
  const n = model.labels.length;
  const rata = new Array(n).fill(0);
  for (const anggota of model.ensemble) {
    const p = probaSatu(anggota, F);
    for (let i = 0; i < n; i++) rata[i] += p[i] / model.ensemble.length;
  }
  const urut = rata.map((v, i) => [v, i]).sort((a, b) => b[0] - a[0]);
  const [skor, idx] = urut[0];
  const margin = skor - urut[1][0];
  const label = model.labels[idx];
  return {
    label, skor, margin,
    diterima: label !== 'BUKAN_ISYARAT' &&
      skor >= (model.ambang_per_kelas_saran?.[label]?.ambang ?? model.ambang_saran ?? 0.5) &&
      margin >= (model.ambang_per_kelas_saran?.[label]?.margin ?? model.margin_saran ?? 0.1),
    semua: rata,
  };
}
