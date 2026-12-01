const sharp = require('sharp');
const { processProfilePhoto } = require('../src/utils/profilePhoto');

async function jpegWithGps(width, height) {
  return sharp({ create: { width, height, channels: 3, background: '#2563EB' } })
    .jpeg()
    .withExif({
      IFD0: { Make: 'KameraUji', Model: 'HP Uji' },
      IFD3: { GPSLatitudeRef: 'S', GPSLatitude: '3/1 35/1 0/1', GPSLongitudeRef: 'E', GPSLongitude: '98/1 40/1 0/1' },
    })
    .toBuffer();
}

describe('processProfilePhoto', () => {
  it('JPEG ber-EXIF+GPS menjadi 512x512 JPEG tanpa metadata', async () => {
    const input = await jpegWithGps(1200, 800);
    expect((await sharp(input).metadata()).exif).toBeDefined();

    const output = await processProfilePhoto(input);
    const meta = await sharp(output).metadata();
    expect(meta.format).toBe('jpeg');
    expect([meta.width, meta.height]).toEqual([512, 512]);
    expect(meta.exif).toBeUndefined();
    expect(output.includes(Buffer.from('KameraUji'))).toBe(false);
  });

  it('PNG transparan diberi latar putih, bukan hitam', async () => {
    const input = await sharp({ create: { width: 300, height: 300, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .png().toBuffer();
    const output = await processProfilePhoto(input);
    const { data } = await sharp(output).raw().toBuffer({ resolveWithObject: true });
    expect(data[0]).toBeGreaterThanOrEqual(250);
    expect(data[1]).toBeGreaterThanOrEqual(250);
    expect(data[2]).toBeGreaterThanOrEqual(250);
  });

  it.each([
    ['teks biasa', Buffer.from('bukan gambar')],
    ['header PNG palsu', Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47]), Buffer.from('rusak')])],
    ['file kosong', Buffer.alloc(0)],
  ])('%s ditolak 400 FILE_TYPE_NOT_ALLOWED', async (_, input) => {
    await expect(processProfilePhoto(input)).rejects.toMatchObject({ status: 400, code: 'FILE_TYPE_NOT_ALLOWED' });
  });

  it('gambar melebihi 40 juta piksel ditolak 400 (bom dekompresi)', async () => {
    const input = await sharp({ create: { width: 9000, height: 9000, channels: 3, background: '#ffffff' } })
      .png({ compressionLevel: 9 }).toBuffer();
    await expect(processProfilePhoto(input)).rejects.toMatchObject({ status: 400, code: 'FILE_TYPE_NOT_ALLOWED' });
  });
});
