import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { _electron } from 'playwright';

const seed = process.argv[2] === 'seed';
const root = process.env.RUNNER_TEMP;
const snapshotFile = join(root, 'original-library.json');
const edition = process.argv[3] ?? (seed ? 'zip' : 'exe');
const executableFolders = {
  zip: join(root, 'reader', 'MarginsReader'),
  exe: join(process.env.LOCALAPPDATA, 'Programs', 'MarginsReader'),
  msi: join(process.env.ProgramFiles, 'MarginsReader'),
};
const executablePath = join(executableFolders[edition], 'MarginsReader.exe');

// Look up the profile exactly as a normal reader would on this disposable Windows account.
const app = await _electron.launch({ executablePath, args: [] });
try {
  assert.equal(await app.evaluate(({ app }) => app.getPath('userData')), join(process.env.APPDATA, 'MarginsReader'));
  const page = await app.firstWindow();
  await page.getByText('Windows 앱으로 이용 중 · ' + process.env.READER_VERSION, { exact: true }).waitFor();
  assert.equal(await page.evaluate(() => window.marginsDesktop.platform), 'win32');
  if (seed) {
    for (const file of ['text.pdf', 'korean.epub']) {
      await page.getByLabel('책 파일', { exact: true }).setInputFiles(resolve('fixtures', file));
      if (file.endsWith('.pdf')) {
        await page.waitForFunction(() => document.querySelector('.textLayer')?.textContent.trim());
        const number = page.getByRole('textbox', { name: '페이지 번호' });
        await number.fill('2');
        await number.press('Enter');
        await page.waitForFunction(() => document.querySelector('[aria-label="페이지 번호"]').value === '2' && document.querySelector('.history-bar')?.getAttribute('aria-busy') === 'false');
        await page.getByRole('button', { name: '북마크 추가' }).click();
        await page.getByRole('button', { name: '메모 수정' }).click();
        await page.getByRole('textbox', { name: '메모', exact: true }).fill('설치판에서 이어 읽기');
        await page.getByRole('button', { name: '저장', exact: true }).click();
      } else {
        await page.frameLocator('iframe').first().getByRole('heading', { name: '출발' }).waitFor();
      }
      await page.getByRole('link', { name: '서재로 돌아가기' }).click();
    }
  }
  await page.getByText('전체 2권', { exact: true }).waitFor();
  if (seed) {
    await page.locator('.library-book .book-more').first().click();
    await page.getByRole('button', { name: / 책장에 담기$/ }).click();
    const picker = page.getByRole('dialog', { name: '책장에 담기', exact: true });
    await picker.getByLabel('새 책장 이름', { exact: true }).fill('설치 확인');
    await picker.getByRole('button', { name: '책장 추가', exact: true }).click();
    await picker.getByRole('button', { name: '저장', exact: true }).click();
    await picker.waitFor({ state: 'detached' });
  }
  await page.getByRole('button', { name: '설치 확인 책장 · 1권', exact: true }).waitFor();
  await page.getByRole('button', { name: '여백에 한마디', exact: true }).click();
  await page.getByRole('dialog', { name: '여백에 한마디' }).waitFor();
  await page.getByRole('button', { name: '피드백 창 닫기' }).click();

  const snapshot = await page.evaluate(async () => {
    const read = req => new Promise((resolve, reject) => {
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error);
    });
    const db = await read(indexedDB.open('margins-reader'));
    const names = ['books', 'reading', 'activity', 'preferences'];
    const tx = db.transaction(names);
    const [books, reading, activity, preferences] = await Promise.all(names.map(n => read(tx.objectStore(n).getAll())));
    db.close();
    const files = await Promise.all(books.map(async ({ bytes, ...metadata }) => {
      const hash = await crypto.subtle.digest('SHA-256', await bytes.arrayBuffer());
      return { ...metadata, digest: Array.from(new Uint8Array(hash)) };
    }));
    return { files, reading, activity, preferences };
  });
  if (seed) {
    assert.equal(snapshot.files.length, 2);
    assert.ok(snapshot.reading.some(row => row.location?.page === 2 && row.marks.some(mark => mark.note === '설치판에서 이어 읽기')));
    assert.ok(snapshot.activity.some(session => session.milliseconds > 0));
    await writeFile(snapshotFile, JSON.stringify(snapshot));
  } else {
    assert.deepEqual(snapshot, JSON.parse(await readFile(snapshotFile, 'utf8')));
  }
  if (process.argv[2] === 'check-read') {
    for (const book of snapshot.files) {
      const label = [book.title, book.author, book.format.toUpperCase() + ' 열기'].filter(Boolean).join(' · ');
      const button = page.getByRole('button', { name: label, exact: true });
      await button.click();
      if (book.format === 'pdf') {
        await page.waitForFunction(() => document.querySelector('[aria-label="페이지 번호"]')?.value === '2' && document.querySelector('.textLayer')?.textContent.trim());
      } else {
        await page.frameLocator('iframe').first().getByRole('heading', { name: '출발' }).waitFor();
      }
      await page.getByRole('link', { name: '서재로 돌아가기' }).click();
    }
  }
  console.log(edition, seed ? 'saved original library' : 'matched original library', 'including file hashes, shelf, positions, note and reading history.');
} finally {
  await app.close();
}
