/**
 * Multer/busboy membaca nama file multipart sebagai latin1, sehingga nama UTF-8
 * (mis. "Laporan—final.pdf") menjadi rusak. Kembalikan ke UTF-8 bila hasilnya valid.
 */
function decodeUploadFilename(name) {
  if (typeof name !== 'string' || !/[\u0080-\u00ff]/.test(name)) return name;
  const decoded = Buffer.from(name, 'latin1').toString('utf8');
  // Tanda U+FFFD berarti byte aslinya memang bukan UTF-8: pakai nama apa adanya.
  return decoded.includes('\uFFFD') ? name : decoded;
}

/**
 * Header Content-Disposition aman untuk nama non-ASCII (RFC 6266/5987):
 * filename= berisi versi ASCII, filename*= berisi nama asli UTF-8.
 */
function contentDisposition(name) {
  const original = String(name || 'pengumpulan').replace(/[\r\n]/g, '');
  const asciiFallback = original.replace(/[^\x20-\x7e]/g, '_').replace(/["\\]/g, '_');
  const encoded = encodeURIComponent(original).replace(/['()*]/g, (char) => `%${char.charCodeAt(0).toString(16).toUpperCase()}`);
  return `attachment; filename="${asciiFallback}"; filename*=UTF-8''${encoded}`;
}

module.exports = { decodeUploadFilename, contentDisposition };
