import assert from 'node:assert/strict';
import { test } from 'node:test';
import { isAllowed, parseRobots } from '../src/robots.ts';

const robots = `
User-agent: *
Disallow: /admin/
Disallow: /search
Allow: /search/events$

User-agent: odekake-crawler
Disallow: /private/
`;

test('自分の名前のグループがあればそれを使う', () => {
  const rules = parseRobots(robots, 'odekake-crawler/0.1 (+https://example.com)');
  assert.equal(isAllowed(rules, '/private/a'), false);
  assert.equal(isAllowed(rules, '/admin/'), true);
});

test('なければ * のグループを使い、長く一致した規則を優先する', () => {
  const rules = parseRobots(robots, 'other-bot');
  assert.equal(isAllowed(rules, '/admin/page'), false);
  assert.equal(isAllowed(rules, '/search?q=1'), false);
  assert.equal(isAllowed(rules, '/search/events'), true);
  assert.equal(isAllowed(rules, '/exhibitions/'), true);
});

test('robots.txt が空なら全部許可', () => {
  assert.equal(isAllowed(parseRobots('', 'odekake-crawler'), '/'), true);
});
