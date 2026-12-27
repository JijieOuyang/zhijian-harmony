// node --test tests/regression.mjs  (Node 24, no network or Harmony account)
// Load the real ArkTS event handlers without instantiating ArkUI views.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';

const source = file => readFileSync(new URL('../entry/src/main/ets/' + file, import.meta.url), 'utf8').replaceAll('\r', '');
const index = source('pages/Index.ets');
const brand = source('pages/Brand.ets').split('@Component')[0].replaceAll('export ', '');
const service = source('service/JikeApi.ets');
function method(text, name) {
  const header = new RegExp('^  (?:private )?(?:async )?' + name + '\\(', 'm');
  const start = text.search(header);
  assert.ok(start >= 0, name);
  return text.slice(start, text.indexOf('\n  }', start) + 4);
}
const names = [
  'loadFeed', 'stopPolling', 'switchLoginMode', 'isValidPhone', 'loginBySms', 'sendSms', 'stopSmsTimer',
  'syncSmsTimer', 'createSessionAndPoll', 'schedulePoll', 'checkLogin', 'startQrLogin',
  'stopStoryTimer', 'restartStoryTimer', 'openStorySheet', 'closeStorySheet', 'onPageHide', 'onPageShow',
  'switchTab', 'cancelFeedRestore', 'darkNow', 'pc', 'isYellow', 'accentBg', 'onAccent', 'accentInk', 'pageBg'
];
const script = stripTypeScriptTypes(brand + '\nclass Page {\n' + names.map(n => method(index,n)).join('\n') +
  '\n}\nclass Service {\n' + method(service,'awaitLogin') + '\n}\n({ Page, Service, paletteFor, PALETTES })');

function fixture() {
  let now = 0, id = 0;
  const jobs = new Map();
  const add = fn => { jobs.set(++id,fn); return id; };
  const clear = id => jobs.delete(id);
  const api = {};
  const env = runInNewContext(script, {
    Date: { now: () => now }, setInterval: add, setTimeout: add, clearInterval: clear, clearTimeout: clear,
    ScrollAlign: { START: 0 }, JikeApi: { get: () => api }, toPostUi: raw => raw, http: { RequestMethod: { GET: 'GET' } }
  });
  const page = Object.assign(new env.Page(), {
    qrEpoch: 0, loginTimer: -1, smsTimer: -1, smsCountdown: 0, smsDeadline: 0, loginMode: 'phone',
    phoneNumber: '13800000000', smsSending: false, smsLoginBusy: false, pageActive: true,
    blurInput() {}, toast() {}, feed: [], feedSource: { setItems(items) { this.items = items; } },
    feedCursor: null, sessionEpoch: 1, storyTimer: -1, storyStartTimer: -1, storySheetMode: '',
    storyOpen: false, activeStory: () => ({ id: 'story' }), markActiveStoryRead() {},
    feedRestoreTimer: -1, resetFeedHeader() {}
  });
  return { env, page, api, jobs, advance(ms) { now += ms; for (const f of [...jobs.values()]) f(); } };
}

test('both themes and fallback from retired colors', () => {
  const { env, page } = fixture();
  assert.equal(env.PALETTES.length, 2);
  for (const key of ['mono','mist','sunset','unknown']) assert.equal(env.paletteFor(key).key,'forest');
  for (const [key, mode, bg, fg, ink] of [
    ['forest','light','#146B58','#FFFFFF','#146B58'], ['forest','dark','#ADE4CB','#142320','#ADE4CB'],
    ['yellow','light','#FFD60A','#111111','#8A6D00'], ['yellow','dark','#48484A','#FFFFFF','#E5C543']
  ]) {
    page.accentStyle = key;
    page.themeMode = mode;
    assert.deepEqual([page.accentBg(), page.onAccent(), page.accentInk()], [bg, fg, ink]);
  }
});

test('SMS cooldown survives switching modes and background time', async () => {
  const { api, page, advance, jobs } = fixture();
  let sends = 0;
  api.sendSmsCode = async () => sends++;
  await page.sendSms();
  advance(5100);
  page.switchLoginMode('qr');
  advance(10000);
  page.switchLoginMode('phone');
  await page.sendSms();
  assert.equal(sends,1);
  assert.equal(page.smsCountdown,45);
  page.onPageHide();
  assert.equal(jobs.size,0);
  advance(46000);
  page.onPageShow();
  assert.equal(page.smsCountdown,0);
});

test('invalid phone and non-numeric code never reach the API', async () => {
  const { api, page } = fixture();
  let calls = 0;
  api.loginWithSmsCode = api.sendSmsCode = async () => calls++;
  page.smsCode = 'abcd';
  await page.loginBySms();
  page.phoneNumber = '123';
  await page.sendSms();
  assert.equal(calls,0);
});

test('late session creation is discarded after leaving QR login', async () => {
  const { page, api, jobs } = fixture();
  page.switchLoginMode('qr');
  api.createLoginSession = async () => 'stale';
  const pending = page.createSessionAndPoll(page.qrEpoch);
  page.switchLoginMode('phone');
  await pending;
  assert.equal(page.qrPayload,'');
  assert.equal(jobs.size,0);
});

test('cancelled confirmation does not persist tokens', async () => {
  const { env } = fixture();
  const svc = new env.Service();
  let writes = 0;
  svc.send = async () => ({ status: 200, headers: { 'x-jike-access-token': 'fixture' } });
  svc.saveTokens = async () => writes++;
  await svc.awaitLogin('example', () => false);
  assert.equal(writes,0);
  await svc.awaitLogin('example', () => true);
  assert.equal(writes,1);
});

test('expired QR clears payload and pending error clears on recovery', async () => {
  const { page, api, jobs } = fixture();
  page.qrPayload = 'old';
  page.loginError = 'temporary';
  api.awaitLogin = async () => ({ state:'pending' });
  await page.checkLogin('id',0);
  assert.equal(page.loginError,'');
  api.awaitLogin = async () => ({ state:'expired',message:'expired' });
  await page.checkLogin('id',0);
  assert.equal(page.qrPayload,'');
  assert.equal(jobs.size,0);
});

test('failed refresh retains cursor and pagination deduplicates both pages', async () => {
  const { page, api } = fixture();
  api.getFollowingFeed = async () => ({ posts:[{id:'a'}, {id:'a'}],loadMoreKey:{id:2} });
  await page.loadFeed(true);
  assert.equal(page.feed.length,1);
  api.getFollowingFeed = async () => { throw Error('offline'); };
  await page.loadFeed(true);
  assert.equal(page.feedCursor.id,2);
  await page.loadFeed(false);
  assert.equal(page.feedMoreFailed,true);
  api.getFollowingFeed = async () => ({ posts:[{id:'a'}, {id:'b'}],loadMoreKey:{id:2} });
  await page.loadFeed(false);
  assert.equal(page.feed.length,2);
  assert.equal(page.feedSource.items,page.feed);
  assert.equal(page.feedMoreFailed,false);
  assert.equal(page.feedHasMore,false);
});

test('switching back restores position without a request, second tap refreshes', () => {
  const { page, advance } = fixture();
  let requests = 0, offset = 0;
  Object.assign(page,{ activeTab:0, feed:[{id:'a'}], storiesLoaded:true, discoverLoaded:true,
    readOffset:()=>432, loadFeed:()=>requests++, loadStories:()=>requests++,
    feedScroller:{ scrollTo(p){offset = p.yOffset;}, scrollToIndex(){offset=0;} } });
  page.switchTab(1);
  page.switchTab(0);
  advance(40);
  assert.equal(offset,432);
  assert.equal(requests,0);
  page.switchTab(0);
  assert.equal(requests,2);
});

test('story sheet and background pause progression and resume remaining time', () => {
  const { page, advance } = fixture();
  let next = 0;
  Object.assign(page,{ storyOpen:true, storyViewerStories:[{}], nextStory:()=>next++ });
  page.restartStoryTimer();
  advance(2000);
  page.openStorySheet('likes');
  advance(7000);
  assert.equal(page.storyProgress,0.4);
  page.closeStorySheet();
  page.onPageHide();
  advance(7000);
  page.onPageShow();
  advance(2900);
  assert.equal(next,0);
  advance(100);
  assert.equal(next,1);
});
