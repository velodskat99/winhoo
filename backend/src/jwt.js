const encoder = new TextEncoder();

export function base64url(bytes) {
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToDer(pem) {
  const b64 = pem.replace(/-----(BEGIN|END) [A-Z ]+-----/g, '').replace(/\s+/g, '');
  const binary = atob(b64);
  const der = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) der[i] = binary.charCodeAt(i);
  return der;
}

const keyCache = new Map();

function importSigningKey(privateKeyPem) {
  if (!keyCache.has(privateKeyPem)) {
    keyCache.set(
      privateKeyPem,
      crypto.subtle.importKey('pkcs8', pemToDer(privateKeyPem), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']),
    );
  }
  return keyCache.get(privateKeyPem);
}

/**
 * Sign a JWT with ES256 using Web Crypto (works in Cloudflare Workers and Node >= 20).
 * Web Crypto returns the raw r||s signature, which is exactly the JWS ES256 format.
 * `privateKeyPem` is the PKCS#8 PEM text of Apple's .p8 key file.
 */
export async function signES256JWT({ header, payload, privateKeyPem }) {
  const signingInput = `${base64url(encoder.encode(JSON.stringify(header)))}.${base64url(encoder.encode(JSON.stringify(payload)))}`;
  const key = await importSigningKey(privateKeyPem);
  const signature = await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, encoder.encode(signingInput));
  return `${signingInput}.${base64url(new Uint8Array(signature))}`;
}
