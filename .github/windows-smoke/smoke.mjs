import assert from 'node:assert/strict';
import { join, resolve } from 'node:path';
import { _electron } from 'playwright';

const root = process.env.RUNNER_TEMP;
const executablePath = join(root, 'reader', 'MarginsReader', 'MarginsReader.exe');
const env = { ...process.env, MARGINS_TEST_MODE: '1', MARGINS_USER_DATA: join(root, 'test-library') };
delete env.ELECTRON_RUN_AS_NODE;
for (const firstRun of [true, false]) {
  const app = await _electron.launch({ executablePath, args: [], env });
  try {
    const page = await app.firstWindow();
    await page.getByText('Windows 앱으로 이용 중 · 0.16.4', { exact: true }).waitFor();
    assert.equal(await page.evaluate(() => window.marginsDesktop.platform), 'win32');
    if (firstRun) {
      for (const file of ['text.pdf', 'korean.epub']) {
        await page.getByLabel('책 파일', { exact: true }).setInputFiles(resolve('fixtures', file));
        if (file.endsWith('.pdf')) {
          await page.waitForFunction(() => document.querySelector('.textLayer')?.textContent.trim());
        } else {
          await page.frameLocator('iframe').first().getByRole('heading', { name: '출발' }).waitFor();
        }
        await page.getByRole('link', { name: '서재로 돌아가기' }).click();
      }
    }
    await page.getByText('전체 2권', { exact: true }).waitFor();
    await page.getByRole('button', { name: '여백에 한마디', exact: true }).click();
    await page.getByRole('dialog', { name: '여백에 한마디' }).waitFor();
    await page.getByRole('button', { name: '피드백 창 닫기' }).click();
  } finally {
    await app.close();
  }
}
console.log('Windows download started, rendered PDF and EPUB, and retained both books after restart.');
