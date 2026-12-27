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

const normal = source('model/Normalize.ets').split("from '../util/TimeUtil';")[1].replaceAll('export ', '');
const detailMethods = [
  'refreshUnread','filteredNotices','loadNotifications','loadDiscover','reloadComments','loadMoreComments',
  'commentType','submitComment','loadDetail','webAddress','openWeb','toggleBookmark','isSaved','saveSearches',
  'personalTopics','albumUrls','jumpToComments','applyCommentLikeById','doSearch'
];
const real = stripTypeScriptTypes(normal + '\nclass Page {\n' + detailMethods.map(k => method(index,k)).join('\n') +
  '\n}\nclass Service {\n' + method(service,'addComment') + '\n}\n({ Page, Service, toCommentUi, toNoticeUi, toPostUi })');
function detailFixture() {
  const api = {}, frames = [], calls = [], writes = new Map();
  const env = runInNewContext(real, {
    formatRelativeTime: t => t, JikeApi: { get: () => api }, http: { RequestMethod: { POST:'POST' } },
    NextFrame: class { constructor(f) { frames.push(f); } }
  });
  const page = Object.assign(new env.Page(), {
    getUIContext: () => ({postFrameCallback() {}, getHostContext: () => ({openLink: u=>calls.push(u)})}),
    sessionEpoch:1, detailReqSeq:2, detailPostId:'post', detail:{type:'ORIGINAL_POST'}, commentsSeq:0,
    detailComments:[], commentDraft:'  ', commentImage:'', replyTargetId:'', detailLoading:false,
    notices:[], discoverPosts:[], discoverSeq:3, searchSeq:0, bookmarks:[], recentSearches:[],
    composePrefs:{ putSync:(k,v)=>writes.set(k,v), deleteSync:k=>writes.delete(k), flush:async()=>{} },
    blurInput() {}, toast() {}, syncFeedPost() {}, supplementSearchTopics() {}
  });
  return { api, page, env, frames, calls, writes };
}
test('comments retain images, author fallback and one level of nested replies through likes', () => {
  const {page,env} = detailFixture();
  const c = env.toCommentUi({id:'c',user:{id:'u'},pictures:[{picUrl:'img'}],replies:[
    {id:'r',content:'hello',replies:[{id:'skip'}]}]});
  page.detailComments=[c];
  page.applyCommentLikeById('c',true);
  const updated=page.detailComments[0];
  assert.equal(updated.authorUsername,'u');
  assert.equal(updated.imageUrls[0],'img');
  assert.equal(updated.replies[0].content,'hello');
  assert.equal(updated.replies[0].replies.length,0);
  assert.equal(updated.likeCount,1);
  assert.equal(env.toPostUi({target:{id:'source'}}).targetId,'source');
});
test('notification actor and target survive new and legacy shapes and all includes other', () => {
  const {page,env} = detailFixture();
  for(const obj of [{actionItem:{users:[{username:'u'}]}},{user:{id:'u'}},{actors:[{id:'u'}]},{users:[{id:'u'}]}]){
    const n=env.toNoticeUi({...obj,target:{id:'post'}});
    assert.equal(n.actorUsername,'u');
    assert.equal(n.targetId,'post');
  }
  Object.assign(page,{notices:[{kind:'other'},{kind:'like'}],noticeCategory:'all'});
  assert.equal(page.filteredNotices().length,2);
});
test('offline refresh preserves notification/discover cursors and unread badge',async()=>{
  const {page,api}=detailFixture();
  api.getNotifications=api.getUnreadCount=api.getRecommendFeed=async()=>{throw Error('offline');};
  Object.assign(page,{noticeCursor:'n',discoverCursor:'d',discoverHasMore:false,unreadCount:7});
  await Promise.all([page.loadNotifications(true),page.refreshUnread(),page.loadDiscover(true)]);
  assert.deepEqual([page.noticeCursor,page.discoverCursor,page.discoverHasMore,page.unreadCount],['n','d',false,7]);
});
test('late pagination cannot overwrite refreshed comments and repeated cursors stop',async()=>{
  const {page,api}=detailFixture();
  page.commentCursor={id:1};
  let release;
  api.getComments=()=>new Promise(r=>release=r);
  const older=page.loadMoreComments();
  api.getComments=async()=>({comments:[{id:'new'}],loadMoreKey:{id:2}});
  await page.reloadComments();
  release({comments:[{id:'old'}],loadMoreKey:null});
  await older;
  assert.equal(page.detailComments[0].id,'new');
  await page.loadMoreComments();
  assert.equal(page.detailHasMoreComments,false);
  assert.equal(page.commentCursor,null);
});
test('image upload cancelled by navigation never sends to a different detail',async()=>{
  const {page,api}=detailFixture();
  let posted=0;
  page.commentImage='file';
  api.uploadImage=async()=>{page.detailReqSeq++;return 'key';};
  api.addComment=async()=>posted++;
  await page.submitComment();
  assert.equal(posted,0);
});
test('failed comment keeps attachment and reply, successful retry clears them',async()=>{
  const {page,api,env}=detailFixture();
  Object.assign(page,{commentImage:'file',replyTargetId:'r',detail:{type:'REPOST'}});
  api.uploadImage=async()=>'key';
  api.addComment=async()=>{throw Error('network');};
  await page.submitComment();
  assert.equal(page.commentImage,'file');
  assert.equal(page.replyTargetId,'r');
  assert.equal(page.commentSending,false);
  const service=new env.Service();
  service.authed=async(method,path,body)=>{assert.equal(body.targetType,'REPOST');assert.equal(body.pictureKeys[0],'key');
    assert.equal(body.replyToCommentId,'r'); assert.equal(body.targetId,'post');};
  service.ensureOk=()=>{};
  api.addComment=service.addComment.bind(service);
  api.getComments=async()=>({comments:[],loadMoreKey:null});
  await page.submitComment();
  assert.equal(page.commentImage,'');
  assert.equal(page.replyTargetId,'');
});
test('comment jump waits for layout, coalesces and ignores stale frames',()=>{
  const {page,frames,calls}=detailFixture();
  Object.assign(page,{screen:'detail',jumpRequested:true,commentAnchor:121,detailScroller:{scrollTo:v=>calls.push(v)}});
  page.jumpToComments();page.detailReqSeq++;frames.shift()();
  assert.equal(calls.length,0);
  page.jumpToComments();page.jumpToComments();frames.forEach(f=>f());
  assert.equal(calls.length,1);
  assert.equal(calls[0].yOffset,121);
});
test('detail and comments start together, unavailable post keeps comments',async()=>{
  const {api,page}=detailFixture();
  let complete;
  api.getPostDetail=()=>new Promise(r=>complete=r);
  api.getComments=async()=>({comments:[{id:'c'}],loadMoreKey:null});
  const wait=page.loadDetail(2);
  await new Promise(r=>setImmediate(r));
  assert.equal(page.detailComments[0].id,'c');
  complete({id:'wrong'});
  await wait;
  assert.equal(page.detailUnavailable,true);
  assert.equal(page.detailLoading,false);
});
test('link routes encode ids and never dispatch executable or non-web schemes',async()=>{
  const {page,calls}=detailFixture();
  assert.equal(page.webAddress({id:'a/b',type:'REPOST'}),'https://web.okjike.com/repost/a%2Fb');
  for(const url of ['file:///tmp','javascript:alert(1)','https://u@example.com','https://example.com/ok'])await page.openWeb(url);
  assert.deepEqual(calls,['https://example.com/ok']);
});
test('account bookmarks persist excerpts only and remove cleanly',async()=>{
  const {page,writes}=detailFixture();
  const item={id:'a',authorName:'A',type:'ORIGINAL_POST',content:'x'.repeat(200),avatarUrl:'sensitive'};
  await page.toggleBookmark(item);
  assert.equal(page.isSaved('a'),true);
  const row=JSON.parse(writes.get('bookmarks_v1')[0]);
  assert.equal(row[3].length,120);
  assert.equal(row.includes('sensitive'),false);
  await page.toggleBookmark(item);
  assert.equal(writes.size,0);
});
test('history deduplicates successful queries, keeps eight and clears',async()=>{
  const {api,page,writes}=detailFixture();
  api.search=async()=>({posts:[],users:[],topics:[]});
  for(const kw of ['0','1','2','3','4','5','6','7','8','3']){page.keyword=kw;await page.doSearch();}
  assert.deepEqual(JSON.parse(writes.get('searches_v1')),['3','8','7','6','5','4','2','1']);
  await page.saveSearches([]);
  assert.equal(writes.get('searches_v1'),'[]');
});
test('web links navigate directly and never include tracking parameters or enter search history',async()=>{
  const {page,api,calls,writes}=detailFixture();
  api.search=async()=>assert.fail('unexpected search');
  page.openDetailById=page.openTopic=page.openUser=id=>calls.push(id);
  for (const route of ['originalPost/a','topic/b','user/c','repost/d']) {
    page.keyword='https://web.okjike.com/'+route+'?from=test';
    await page.doSearch();
  }
  assert.deepEqual(calls,['a','b','c','https://web.okjike.com/repost/d']);
  assert.equal(writes.size,0);
});
test('video metadata and collection notices keep their action',()=>{
  const {env}=detailFixture();
  const video=env.toPostUi({id:'v',video:{image:{picUrl:'cover'}}});
  assert.equal(video.hasVideo,true);
  assert.equal(video.videoCover,'cover');
  assert.equal(env.toNoticeUi({type:'COLLECT'}).kind,'like');
});
test('single item updates notify only matching lazy rows',()=>{
  const data=index.slice(index.indexOf('class PostDataSource'),index.indexOf('@Entry'));
  const {Page,PostDataSource}=runInNewContext(stripTypeScriptTypes(data+'\nclass Page {\n'+
    method(index,'syncFeedPost')+'\n}\n({Page,PostDataSource})'));
  const page=Object.assign(new Page(),{feed:[{id:'a'},{id:'b'}],myPosts:[{id:'c'}],searchPosts:[],
    topicPosts:[],discoverPosts:[],userPosts:[],detail:{id:'b'},feedSource:new PostDataSource(),myPostsSource:new PostDataSource()});
  const changed=[];
  for (const key of ['feed','myPosts']){
    const src=page[key+'Source'];
    src.setItems(page[key]);
    src.registerDataChangeListener({onDataChange:i=>changed.push([key,i]),onDataReloaded:()=>assert.fail('reloaded')});
  }
  page.syncFeedPost({id:'b',liked:true});
  assert.deepEqual(changed,[['feed',1]]);
  assert.equal(page.feedSource.getData(1).liked,true);
  assert.equal(page.detail.liked,true);
});
test('old followers response never ends a new request loading state',async()=>{
  const {page,api}=detailFixture();
  const Loader=runInNewContext(stripTypeScriptTypes('class Loader {\n'+method(index,'loadUserList')+'\n}\nLoader'),
    {JikeApi:{get:()=>api}});
  const loader=Object.assign(new Loader(),page,{userListSeq:1,userListKind:'following'});
  api.getUserFollowingList=async()=>{loader.userListSeq++;return {users:[]};};
  await loader.loadUserList(true);
  assert.equal(loader.userListLoading,true);
});
