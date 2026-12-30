// Показывает папку docs на своём компьютере: http://localhost:4173
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { basename, extname } from 'node:path';
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.webmanifest': 'application/manifest+json' };
createServer(async (req, res) => {
  const name = basename(new URL(req.url, 'http://localhost').pathname) || 'index.html';
  try {
    const body = await readFile(new URL('../docs/' + name, import.meta.url));
    res.writeHead(200, { 'content-type': (types[extname(name)] || 'application/octet-stream') + '; charset=utf-8', 'cache-control': 'no-store' }).end(body);
  } catch { res.writeHead(404).end(); }
}).listen(4173, '127.0.0.1');
