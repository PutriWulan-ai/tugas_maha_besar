import test from 'node:test';
import assert from 'node:assert/strict';
import { b64url, buildJwt } from './push.ts';
import { safeEqual, sha256, normCode, isValidId } from './common.ts';

test('buildJwt: tanda tangan RS256 valid & klaim benar', async () => {
  const kp = await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true, ['sign', 'verify'],
  );
  const der = new Uint8Array(await crypto.subtle.exportKey('pkcs8', kp.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${Buffer.from(der).toString('base64').match(/.{1,64}/g)!.join('\n')}\n-----END PRIVATE KEY-----\n`;
  const jwt = await buildJwt({ client_email: 'sa@p.iam.gserviceaccount.com', private_key: pem, project_id: 'p' }, 1_700_000_000);
  const [h, c, s] = jwt.split('.');
  const claims = JSON.parse(Buffer.from(c, 'base64url').toString());
  assert.equal(claims.iss, 'sa@p.iam.gserviceaccount.com');
  assert.equal(claims.exp - claims.iat, 3600);
  assert.equal(claims.scope, 'https://www.googleapis.com/auth/firebase.messaging');
  const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', kp.publicKey, Buffer.from(s, 'base64url'), new TextEncoder().encode(`${h}.${c}`));
  assert.equal(ok, true);
});

test('b64url tanpa padding / karakter tidak aman', () => {
  assert.equal(b64url('???>>>'), 'Pz8_Pj4-');
});

test('sha256, safeEqual, normalisasi kode & ID', async () => {
  assert.equal(await sha256('abc'), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  assert.equal(safeEqual('abcd', 'abcd'), true);
  assert.equal(safeEqual('abcd', 'abce'), false);
  assert.equal(safeEqual('', ''), false);
  assert.equal(normCode(' k7q2-9xma '), 'K7Q29XMA');
  assert.equal(isValidId('HG-0001'), true);
  assert.equal(isValidId('x y'), false);
});
