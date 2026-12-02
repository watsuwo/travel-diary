import { test } from 'node:test';
import assert from 'node:assert/strict';
import { photosToDelete } from './memoryPhotos.js';

const dir = 'pairs/p1/memories/m1/';

test('作っただけなら、何も消さない', () => {
  assert.equal(photosToDelete('p1', 'm1', undefined, { photos: [`${dir}a.jpg`] }), null);
});

test('思い出を消したら、その思い出の置き場所の下を全部消す', () => {
  assert.deepEqual(photosToDelete('p1', 'm1', { photos: [`${dir}a.jpg`] }, undefined), { prefix: dir });
});

test('外した写真だけを消す。残した・足した写真は消さない', () => {
  assert.deepEqual(
    photosToDelete('p1', 'm1', { photos: [`${dir}a.jpg`, `${dir}b.jpg`] }, { photos: [`${dir}b.jpg`, `${dir}c.jpg`] }),
    { files: [`${dir}a.jpg`] },
  );
});

test('写真が変わらなければ、何も消さない', () => {
  assert.equal(photosToDelete('p1', 'm1', { photos: [`${dir}a.jpg`] }, { photos: [`${dir}a.jpg`], title: 'x' }), null);
});

test('ほかの思い出・ほかのペア・形の違うパス・文字列でない値は消さない', () => {
  assert.equal(
    photosToDelete(
      'p1',
      'm1',
      {
        photos: [
          'pairs/p1/memories/m2/a.jpg',
          'pairs/p2/memories/m1/a.jpg',
          `${dir}../m2/a.jpg`,
          `${dir}sub/a.jpg`,
          `${dir}`,
          42,
        ],
      },
      { photos: [] },
    ),
    null,
  );
});

test('ID がおかしければ投げる', () => {
  assert.throws(() => photosToDelete('../x', 'm1', { photos: [] }, undefined));
});
