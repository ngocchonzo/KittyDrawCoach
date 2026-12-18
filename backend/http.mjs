const maxBodySize = 4 * 1024 * 1024;

export class RequestError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export async function readJSON(request, limit = maxBodySize) {
  if (request.headers['content-type']?.split(';')[0].trim() !== 'application/json') {
    throw new RequestError(415, 'Use application/json.');
  }
  const chunks = [];
  let size = 0;
  for await (const chunk of request.iterator({ destroyOnReturn: false })) {
    size += chunk.length;
    if (size > limit) {
      request.resume();
      throw new RequestError(413, limit !== maxBodySize ? 'Request too large.' : 'The drawing photo is too large.');
    }
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8'));
  } catch {
    throw new RequestError(400, 'The request must contain valid JSON.');
  }
}

export function decodeJPEG(photo) {
  if (typeof photo !== 'string' || !/^[A-Za-z0-9+/]+={0,2}$/.test(photo) ||
      photo.length % 4 !== 0) {
    throw new RequestError(400, 'A JPEG drawing photo is required.');
  }
  const jpeg = Buffer.from(photo, 'base64');
  if (jpeg.length < 4 || jpeg[0] !== 0xff || jpeg[1] !== 0xd8 ||
      jpeg.at(-2) !== 0xff || jpeg.at(-1) !== 0xd9) {
    throw new RequestError(400, 'Choose a JPEG drawing photo.');
  }
  return jpeg;
}

export function sendJSON(response, status, body) {
  if (response.destroyed) return;
  response.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  response.end(JSON.stringify(body));
}
