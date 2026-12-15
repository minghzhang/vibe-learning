import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { material, startAgent } from './codex.mjs';

function project(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'vl-test-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const cwd = path.join(dir, 'project');
  fs.mkdirSync(path.join(cwd, 'files'), { recursive: true });
  return cwd;
}

test('笔记只能在 files/ 新建，开题和无工具模式不能写', t => {
  const cwd = project(t);
  const save = (p, mode = 'learn') => material(cwd, mode, false, 'save_note', { path: p, content: '月相' });
  for (const p of ['files/../a.md', 'files/.a.md', 'files/test.html', 'topic.json', 'files/sub/a.md']) {
    assert.throws(() => save(p));
  }
  const p = 'files/速查.md';
  assert.throws(() => save(p, 'research'));
  assert.throws(() => save(p, 'none'));
  assert.equal(save(p), p);
  assert.throws(() => save(p));
  assert.equal(material(cwd, 'research', false, 'read_material', { path: p }), '月相');
  assert.throws(() => material(cwd, 'none', false, 'read_material', { path: p }));
});

test('拒绝目录穿越、越权读取和符号链接', t => {
  const cwd = project(t);
  const outside = path.join(path.dirname(cwd), 'outside.md');
  fs.writeFileSync(outside, 'outside');
  fs.symlinkSync(outside, path.join(cwd, 'link.md'));
  for (const p of ['../outside.md', outside, 'link.md']) {
    assert.throws(() => material(cwd, 'learn', false, 'read_material', { path: p }));
  }
  fs.rmdirSync(path.join(cwd, 'files'));
  fs.symlinkSync(path.dirname(cwd), path.join(cwd, 'files'));
  assert.throws(() => material(cwd, 'learn', true, 'save_note', { path: 'files/new.md', content: 'test' }));
});

test('停止回答可以重复调用，不等待模型输出', async t => {
  const run = startAgent({ cwd: project(t), tools: 'none', prompt: 'test' });
  run.kill();
  run.kill();
  assert.equal((await run.done).error, 'cancelled');
});
