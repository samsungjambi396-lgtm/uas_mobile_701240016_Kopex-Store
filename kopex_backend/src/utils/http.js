export class HttpError extends Error {
  constructor(status, message, errors) {
    super(message);
    this.status = status;
    if (errors) this.errors = errors;
  }
}

export function ok(res, data, message = 'OK', status = 200) {
  return res.status(status).json({ success: true, message, data });
}

export function asyncHandler(handler) {
  return (req, res, next) =>
    Promise.resolve(handler(req, res, next)).catch(next);
}

export function errorHandler(err, _req, res, _next) {
  if (err instanceof HttpError) {
    return res.status(err.status).json({
      success: false,
      message: err.message,
      ...(err.errors ? { errors: err.errors } : {}),
    });
  }

  if (err instanceof SyntaxError && 'body' in err) {
    return res.status(422).json({
      success: false,
      message: 'Format JSON tidak valid.',
    });
  }

  console.error(err);
  return res.status(500).json({
    success: false,
    message: 'Server sedang gangguan. Coba lagi nanti.',
  });
}
