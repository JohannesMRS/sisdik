function notFoundHandler(req, res) {
  res.status(404).json({
    error: {
      code: 'NOT_FOUND',
      message: 'Rute tidak ditemukan.',
      details: [],
    },
  });
}

function errorHandler(error, req, res, next) {
  // Error dari body parser Express: body terlalu besar atau JSON rusak.
  if (error.type === 'entity.too.large') {
    error.code = 'PAYLOAD_TOO_LARGE';
    error.publicMessage = 'Ukuran data permintaan terlalu besar.';
  } else if (error.type === 'entity.parse.failed') {
    error.code = 'VALIDATION_ERROR';
    error.publicMessage = 'Format data permintaan tidak valid.';
  }
  if (error.code === 'LIMIT_FILE_SIZE') {
    error.status = 413;
    error.code = 'FILE_TOO_LARGE';
    error.publicMessage = 'Ukuran file maksimal 10 MB.';
  }

  const status = error.status || 500;
  const code = error.code || 'INTERNAL_SERVER_ERROR';
  if (status >= 500 && process.env.NODE_ENV !== 'test') {
    // Catat penyebab teknis di terminal server saja; tanpa body, query string, header, atau token.
    console.error(`[${new Date().toISOString()}] ${status} ${code} ${req.method} ${req.baseUrl}${req.path}\n${error.stack || error.message}`);
  }
  res.status(status).json({
    error: {
      code,
      message: status >= 500
        ? 'Terjadi gangguan pada server. Coba lagi sebentar lagi.'
        : (error.publicMessage || 'Permintaan tidak dapat diproses.'),
      details: status >= 500 ? [] : (error.details || []),
    },
  });
}

module.exports = { notFoundHandler, errorHandler };
