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
  'resetStoryFlight', 'openStorySheet', 'closeStorySheet', 'onPageHide', 'onPageShow',
  'barScrolling','setShowStories','setAutoHideBar','loadStories','postCountText','postCountHint',
  'loadMyPosts','profilePage','loadMoreMyPosts','loadUserPosts','nearProfileEnd','localPhone',
  'schedulePaging','canPage','cancelPaging','trackCursor','myUsername','resetBar','filteredBookmarks',
  'resumeOnline','emptyOfflineTab','checkNetwork','routeChanged','handleTabTap',
  'switchTab','animateSelectedTab', 'refreshHome', 'cancelFeedRefresh', 'trackFeed', 'finishPreview', 'changeStory','activeStory','nextStory','prevStory', 'darkNow', 'pc', 'isYellow', 'accentBg', 'onAccent', 'accentInk', 'pageBg'
];
const script = stripTypeScriptTypes(brand + '\nclass Page {\n' + names.map(n => method(index,n)).join('\n') +
  '\n}\nclass Service {\n' + method(service,'awaitLogin') + '\n}\n({ Page, Service, paletteFor, PALETTES })');

function fixture() {
  let now = 0, id = 0;
  const jobs = new Map();
  const delays = new Map();
  const add = (fn,ms) => { jobs.set(++id,fn); delays.set(id,ms); return id; };
  const clear = id => jobs.delete(id);
  const api = {};
  const connection = { hasDefaultNetSync:()=>true, getDefaultNetSync:()=>({}), getNetCapabilitiesSync:()=>({}) };
  const env = runInNewContext(script, { connection, Curve:{EaseOut:1,EaseInOut:2},
    Date: { now: () => now }, setInterval: add, setTimeout: add, clearInterval: clear, clearTimeout: clear,
    ScrollAlign: { START: 0 }, Edge:{Top:0}, JikeApi: { get: () => api }, toPostUi: raw => raw, http: { RequestMethod: { GET: 'GET' } }
  });
  const page = Object.assign(new env.Page(), {
    pagingTimer:-1, barTimer:-1, mineKeys:new Set(), userKeys:new Set(), offline:false,
    qrEpoch: 0, loginTimer: -1, smsTimer: -1, smsCountdown: 0, smsDeadline: 0, loginMode: 'phone',
    showStories:true, loadActiveStoryComments(){}, storiesSeq:0, profileLoaded:true,
    phoneNumber: '13800000000', smsSending: false, smsLoginBusy: false, pageActive: true,
    blurInput() {}, toast() {}, feed: [], feedSource: { setItems(items) { this.items = items; } },
    feedCursor: null, sessionEpoch: 1, storyFlight: 0, storySheetMode: '',
    storyOpen: false, activeStory: () => ({ id: 'story' }), markActiveStoryRead() {},
    refreshDelay: -1, resetFeedHeader() {}, updateSystemBars() {}
  });
  return { env, page, api, jobs, delays, connection, advance(ms) { now += ms; for (const f of [...jobs.values()]) f(); } };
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
  let requests = 0, offset = 432;
  Object.assign(page,{ activeTab:0, feed:[{id:'a'}], storiesLoaded:true, discoverLoaded:true,
    readOffset:()=>offset, loadFeed:()=>requests++, loadStories:()=>requests++,
    feedScroller:{ scrollTo(p){offset = p.yOffset;}, scrollToIndex(){offset=0;} } });
  page.switchTab(1);
  page.switchTab(0);
  advance(40);
  assert.equal(offset,432);
  assert.equal(requests,0);
  page.switchTab(0);
  assert.equal(requests,2);
  assert.equal(offset,0);
  assert.equal(page.feedRefreshing,true);
});

test('story stays open across sheet, background and idle time', () => {
  const { page, advance } = fixture();
  let next = 0;
  Object.assign(page,{ storyOpen:true, storyViewerStories:[{}], nextStory:()=>next++ });
  page.markActiveStoryRead();
  advance(2000);
  page.openStorySheet();
  advance(7000);
  assert.equal(page.storyOpen,true);
  page.closeStorySheet();
  page.onPageHide();
  advance(7000);
  page.onPageShow();
  advance(2900);
  assert.equal(next,0);
  advance(60000);
  assert.equal(next,0);
});

const normal = source('model/Normalize.ets').split("from '../util/TimeUtil';")[1].replaceAll('export ', '');
const webTools = source('util/WebLinks.ets').replaceAll('export ', '');
const postFactories = index.slice(index.indexOf('function emptyPostUi('),index.indexOf('function copyUserUi('));
const detailMethods = [
  'postBody','openOriginal','fillAuthorAvatar','browserBack','closeBrowser','onBackPress',
  'refreshUnread','filteredNotices','loadNotifications','loadDiscover','reloadComments','loadMoreComments','selectCommentOrder','sortedComments',
  'openSharedLink',
  'commentType','submitComment','loadDetail','webAddress','openWeb','toggleBookmark','bookmarkPhotos','isSaved','saveSearches',
  'personalTopics','albumUrls','singleImgW','singleImgH','singleImgRatio','previewVideo','nextVideoSource','retryVideo','closeVideo','clearVideoTimer','jumpToComments','applyCommentLikeById','doSearch'
];
const real = stripTypeScriptTypes(normal + webTools + postFactories + '\nclass Page {\n' + detailMethods.map(k => method(index,k)).join('\n') +
  '\n}\nclass Service {\n' + method(service,'addComment') + '\n' + method(service,'editProfile') + '\n}\n({ Page, Service, mediaSite, pageCard, commentPieces, toTopicUi, toUserUi, toCommentUi, toNoticeUi, toPostUi, compactBody, isWebAddress })');
function detailFixture() {
  const api = {}, frames = [], calls = [], writes = new Map();
  const env = runInNewContext(real, {
    setTimeout: f=>{frames.push(f);return 1;}, clearTimeout() {},
    formatRelativeTime: t => t, JikeApi: { get: () => api }, http: { RequestMethod: { POST:'POST' } },
    NextFrame: class { constructor(f) { frames.push(f); } }
  });
  const page = Object.assign(new env.Page(), {
    getUIContext: () => ({postFrameCallback() {}, getHostContext: () => ({openLink: u=>calls.push(u)})}),
    sessionEpoch:1, detailReqSeq:2, detailPostId:'post', detail:{type:'ORIGINAL_POST'}, commentsSeq:0,
    detailOrder:'LIKES',detailComments:[], commentDraft:'  ', commentImage:'', replyTargetId:'', detailLoading:false,
    discoverSource:{setItems(){}}, notices:[], discoverPosts:[], discoverSeq:3, searchSeq:0, bookmarks:[], recentSearches:[],
    composePrefs:{ putSync:(k,v)=>writes.set(k,v), deleteSync:k=>writes.delete(k), flush:async()=>{} },
    blurInput() {}, toast() {}, syncFeedPost() {}, supplementSearchTopics() {}, updateSystemBars() {}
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
  assert.deepEqual(calls,[]);
  assert.equal(page.browserAddress,'https://example.com/ok');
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
  page.openDetailById=page.openTopic=page.openUser=page.viewRepost=id=>calls.push(id);
  for (const route of ['originalPost/a','topic/b','user/c','repost/d']) {
    page.keyword='https://web.okjike.com/'+route+'?from=test';
    await page.doSearch();
  }
  assert.deepEqual(calls,['a','b','c','d']);
  assert.equal(writes.size,0);
});
test('video metadata and likes exclude collections',()=>{
  const {env}=detailFixture();
  const video=env.toPostUi({id:'v',video:{image:{picUrl:'cover'}}});
  assert.equal(video.hasVideo,true);
  assert.equal(video.videoCover,'cover');
  assert.equal(env.toNoticeUi({type:'COLLECT'}).kind,'other');
  assert.equal(env.toNoticeUi({type:'LIKE'}).kind,'like');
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

test('repeat tap at the top shows refresh and coalesces simultaneous pull and tap',async()=>{
  const {page,advance}=fixture();
  let requests=0;
  Object.assign(page,{activeTab:0,feed:[{id:'1'}],readOffset:()=>0,loadFeed:async()=>requests++,
    loadStories:async()=>requests++,feedScroller:{scrollToIndex(){assert.fail('redundant scroll');}}});
  page.switchTab(0);
  assert.equal(page.feedRefreshing,true);
  await page.refreshHome();
  await new Promise(r=>setImmediate(r));
  assert.equal(requests,2);
  advance(700);
  assert.equal(page.feedRefreshing,false);
  assert.equal(page.feedRefreshBusy,false);
});
test('slow story list cannot lock feed refresh or trigger duplicate feed requests',async()=>{
  const {page,advance}=fixture();
  let resolve;
  page.loadStories=()=>new Promise(r=>resolve=r);
  page.loadFeed=async()=>{};
  await page.refreshHome();
  advance(700);
  assert.equal(page.feedRefreshing,false);
  resolve();
});
test('manual story navigation never starts an auto-dismiss timer',()=>{
  const {page,jobs,advance}=fixture();
  delete page.activeStory;
  Object.assign(page,{storyOpen:true,pendingStoryLikes:new Set(),storyViewerStories:[{id:'first'},{id:'second'},{id:'third'}],storyIndex:0});
  page.markActiveStoryRead(); advance(1800); page.nextStory();
  assert.equal(page.activeStory().id,'second');
  assert.equal(jobs.size,0);
  page.prevStory();assert.equal(page.storyIndex,0);page.changeStory(2);
  page.changeStory(3);assert.equal(page.storyIndex,2);
  page.nextStory();advance(60000);assert.equal(jobs.size,0);assert.equal(page.storyOpen,true);
});
test('interrupted image transition cannot leave an input shield or close a later preview',()=>{
  const {page}=fixture();
  Object.assign(page,{previewOpen:true,previewClosing:true,previewSequence:3,previewExitTimer:-1});
  page.finishPreview(2);assert.equal(page.previewOpen,true);
  page.finishPreview(3);assert.equal(page.previewOpen,false);
  assert.equal(page.previewClosing,false);
});
test('single-image caps apply to portrait, landscape, comment and narrow layouts',()=>{
  const {page}=detailFixture();
  for(const width of [300,366,460,768])for(const ratio of [0,0.12,0.9,1,1.333,2.4,8]){
    page.pageWidth=width;
    assert.ok(page.singleImgW(ratio,'feed')<=Math.min(width-60,268));
    assert.ok(page.singleImgH(ratio,'feed')<=219);
    assert.ok(page.singleImgH(ratio,'comment')<=125);
  }
});
test('metadata retains source and title without requiring the old preview card',()=>{
  const {env}=detailFixture();
  const p=env.toPostUi({content:'word',linkInfo:{title:'example',description:'summary',linkUrl:'https://example.org/page',pictureUrl:'https://example.org/a.jpg'}});
  assert.deepEqual([p.linkSource,p.linkTitle,p.linkImage,p.linkDescription],['example.org','example','https://example.org/a.jpg','summary']);
  assert.equal(env.toPostUi({content:'链接 https://example.org/page。'}).linkUrl,'https://example.org/page');
  assert.equal(env.toPostUi({linkInfo:{linkUrl:'javascript:bad'}}).linkUrl,'');
});
test('video source selection and playback fallback accept web media only',()=>{
  const {env}=detailFixture();
  for(const name of ['playUrl','mediaUrl','videoUrl','url','mp4Url','hlsUrl']){
    assert.equal(env.toPostUi({video:{[name]:'https://test.invalid/a.mp4'}}).videoUrl,'https://test.invalid/a.mp4');
  }
  assert.equal(env.toPostUi({video:{url:'file:///private'}}).videoUrl,'');
  assert.equal(env.toPostUi({content:'https://test.invalid/a.mp4?query=1'}).hasVideo,true);
});
test('closing video preview ignores slow detail response',async()=>{
  const {page,api}=detailFixture();
  let finish;
  page.videoRequest=0;
  api.getPostDetail=()=>new Promise(resolve=>finish=resolve);
  const wait=page.previewVideo({id:'v'});
  page.closeVideo();
  finish({id:'v',videoUrl:'https://example.org/first.mp4'});
  await wait;
  assert.equal(page.videoOpen,false);
  assert.equal(page.videoSource,'');
});
test('media grid keeps thumbnails aligned without replacing gallery originals',()=>{
  const {env}=detailFixture();
  const pictures=[{picUrl:'large',middlePicUrl:'https://e.org/m',smallPicUrl:'https://e.org/s'}, {},{picUrl:'second'}];
  const post=env.toPostUi({pictures});
  assert.deepEqual([...post.imageUrls],['large','second']);
  assert.deepEqual([...post.thumbnailUrls],['https://e.org/s','second']);
  assert.equal(env.toPostUi({pictures:pictures.slice(0,1)}).thumbnailUrls[0],'https://e.org/m');
  assert.equal(env.toPostUi({video:{url:{}}}).videoUrl,'');
});
test('video timeout releases loading and cannot replace a later player',async()=>{
  const {page,api,frames}=detailFixture();
  let resolve;
  page.videoRequest=0;
  api.getPostDetail=()=>new Promise(r=>resolve=r);
  const request=page.previewVideo({id:'one'});
  frames[0]();
  assert.match(page.videoError,/超时/);
  page.closeVideo();
  await page.previewVideo({id:'two',videoUrl:'https://example.org/two.mp4'});
  resolve({id:'one',videoUrl:'https://example.org/one.mp4'});
  await request;
  frames[0]();
  assert.equal(page.videoSource,'https://example.org/two.mp4');
  assert.equal(page.videoError,'');
});
test('lazy row identity follows media and text changes but survives page append',()=>{
  const data=index.slice(index.indexOf('class PostDataSource'),index.indexOf('@Entry'));
  const rows=runInNewContext(stripTypeScriptTypes(data+'\nnew PostDataSource()'));
  rows.setItems([{id:'a',linkTitle:'first'}]);
  const key=rows.key('a');
  rows.setItems([{id:'a',linkTitle:'first'},{id:'b'}]);
  assert.equal(rows.key('a'),key);
  rows.setItems([{id:'a',linkTitle:'corrected'}]);
  assert.notEqual(rows.key('a'),key);
});
test('story list deduplicates users, tolerates missing rows and limits concurrency',async()=>{
  const svc=runInNewContext(stripTypeScriptTypes('class Service {\n'+method(service,'readStoryGroup')+'\n'+method(service,'getFollowingStories')+'\n}\nnew Service()'),{
    http:{RequestMethod:{GET:1}},toStoryGroupUi:user=>({latestAt:'2026-01-01',name:user.username})
  });
  let pending=0,max=0,n=0;
  Object.assign(svc,{authed:async()=>({}),parseObject(){},ensureOk(){},
    extractObjectList:()=>['a','a','b','c','d','e',''].map(username=>({user:{username}})),
    async getUserStories(username){n++;max=Math.max(max,++pending);await Promise.resolve();pending--;if(username==='c')throw Error();return [{}];}});
  const groups=await svc.getFollowingStories();
  assert.equal(groups.length,4);assert.equal(n,5);assert.equal(max,3);
});
function profiles(){
  const {page,api,jobs}=fixture();
  const source=()=>({setItems(data){this.data=data;}, append(data){this.data=data;},
    contains(id){return this.data?.some(p=>p.id===id);}});
  Object.assign(page,{profile:{username:'a'},userProfile:{username:'b'},activeTab:0,screen:'main',
    myPosts:[],myPostsSeq:0,myPostsCursor:null,myPostsSource:source(),composePrefs:null,persistMyPostsCache(){},
    userPosts:[],userPostsSeq:0,userPostsCursor:null,userPostsSource:source()});
  return {page,api,jobs};
}
const rows=(from,count)=>Array.from({length:count},(_,i)=>({id:String(i+from)}));
test('my page and other profiles continue beyond 20, deduplicate pinned items and show visible counts',async()=>{
  for (const mine of [true,false]) {
    const {page,api}=profiles();
    const key=mine?'myPosts':'userPosts';
    const load=reset=>mine?page.loadMyPosts('a',reset):page.loadUserPosts('b',reset);
    api.getUserPosts=async(name,limit,cursor)=>cursor===null?
      {posts:rows(0,20),loadMoreKey:{lastId:'19'}}:{posts:rows(19,22),loadMoreKey:null};
    await load(true);
    assert.equal(page.postCountText(-1,page[key].length,page[key+'HasMore'],false),'…');
    assert.equal(page.postCountHint(-1,page[key].length,page[key+'HasMore'],false),'');
    await load(false);
    assert.equal(page[key+'Source'].data.length,41);
    assert.equal(page.postCountText(-1,page[key].length,page[key+'HasMore'],false),'41');
    assert.equal(page.postCountHint(-1,page[key].length,page[key+'HasMore'],false),'共 41 条');
    assert.equal(page.postCountText(82,41,true,false),'82');
    assert.equal(page.postCountHint(82,41,true,false),'共 82 条');
    assert.equal(page.postCountText(-1,0,false,false),'0');
  }
});
test('a failed refresh preserves the cursor and retry is allowed, even for cache-only data',async()=>{
  const {page,api}=profiles();
  page.composePrefs={get:async()=>JSON.stringify(rows(0,20))};
  api.getUserPosts=async()=>{throw Error('offline')};
  await page.loadMyPosts('a',true);
  assert.equal(page.myPosts.length,20);
  assert.equal(page.myPostsFailed,true);
  api.getUserPosts=async()=>({posts:rows(0,20),loadMoreKey:{lastId:'19'}});
  await page.loadMyPosts('a',true);
  api.getUserPosts=async()=>{throw Error()};
  await page.loadMyPosts('a',true);
  assert.equal(page.myPostsCursor.lastId,'19');
  assert.equal(page.myPostsHasMore,true);
  api.getUserPosts=async()=>({posts:rows(20,1),loadMoreKey:null});
  await page.loadMyPosts('a',false);
  assert.equal(page.myPosts.length,21);
  assert.equal(page.myPostsFailed,false);
});
test('a duplicate-only page advances, repeated cursor stops automatic requests',async()=>{
  const {page,api}=profiles();
  let calls=0;
  api.getUserPosts=async()=>({posts:rows(0,1),loadMoreKey:{lastId:++calls===1?'b':'b'}});
  const result=await page.profilePage('a',{lastId:'a'},rows(0,1));
  assert.equal(result.stalled,true);assert.equal(calls,2);
  Object.assign(page,{activeTab:3,myPostsFailed:true,myPostsHasMore:true});
  page.nearProfileEnd(20,true);assert.equal(calls,2);
});
test('old profile response never unlocks a different user request',async()=>{
  const {page,api}=profiles();
  let finish;
  api.getUserPosts=()=>new Promise(r=>finish=r);
  const a=page.loadUserPosts('a',true);
  page.userPostsSeq++;
  finish({posts:rows(0,20),loadMoreKey:null});await a;
  assert.equal(page.userPosts.length,0);assert.equal(page.userPostsLoading,true);
});
test('hiding stories invalidates in-flight requests, skips refresh and persists both switches',async()=>{
  const {page,api}=fixture();
  const saved={};page.persistSetting=(k,v)=>saved[k]=v;
  let resolve,calls=0;
  api.getFollowingStories=()=>{calls++;return new Promise(r=>resolve=r)};
  const pending=page.loadStories(true);
  page.setShowStories(false);resolve([{userId:'stale'}]);await pending;
  assert.equal(page.storyGroups.length,0);await page.loadStories(true);assert.equal(calls,1);
  page.setAutoHideBar(true);assert.deepEqual(saved,{showStories:false,autoHideBar:true});
  page.setShowStories(true);assert.equal(calls,2);resolve([]);
});
test('story header stays hidden when scrolling back up until the list returns to top',()=>{
  const {page}=fixture();
  Object.assign(page,{activeTab:0,headerCollapsed:false,lastFeedOffset:0,feedTravel:0});
  for(let i=0;i<6;i++) page.trackFeed(100);
  assert.equal(page.headerCollapsed,true);
  page.trackFeed(-180); assert.equal(page.headerCollapsed,true);
  page.trackFeed(-100); assert.equal(page.headerCollapsed,true);
});
test('all four tabs delay reveal, cancel it on the next fling and reset on hide',()=>{
  const {page,jobs,delays}=fixture();
  Object.assign(page,{screen:'main',autoHideBar:true,barHidden:false,activeTab:0});
  for(let tab=0;tab<4;tab++){
    page.activeTab=tab;page.barScrolling(tab,true);assert.equal(page.barHidden,true);
    page.barScrolling((tab+1)%4,false);assert.equal(page.barHidden,true);
    page.barScrolling(tab,false);assert.equal(page.barHidden,true);
    assert.equal(delays.get(page.barTimer),600);
    assert.equal(jobs.size,1);page.barScrolling(tab,true);assert.equal(jobs.size,0);
    page.barScrolling(tab,false);const fn=jobs.get(page.barTimer);jobs.delete(page.barTimer);fn();
    assert.equal(page.barHidden,false);
  }
  page.barScrolling(3,true);page.onPageHide();assert.equal(page.barHidden,false);
  page.themeMode='light';
  for(const key of ['forest','yellow']){page.accentStyle=key;assert.equal(page.pageBg(),'#FFFFFF');}
});
test('no web client shortcuts or liker entries remain, shared external links still work',async()=>{
  assert.doesNotMatch(index,/网页版|赞过的人|本机收藏/);
  const {page,calls}=detailFixture();
  page.openTopic=id=>calls.push(id);
  page.openSharedLink('https://web.okjike.com/topic/abc');
  page.openSharedLink('https://web.okjike.com/');
  page.openSharedLink('https://example.org/path');
  assert.deepEqual(calls,['abc']);
  assert.equal(page.browserAddress,'https://example.org/path');
});
test('reselecting profile scrolls back without resetting loaded history or requesting a count',()=>{
  const {page}=profiles();let tops=0;
  Object.assign(page,{activeTab:3,profileLoaded:true,readOffset:()=>400,myPosts:rows(0,212),
    meScroller:{scrollToIndex(i){assert.equal(i,0);tops++}},refreshProfile(){assert.fail('reload')}});
  page.handleTabTap(3);page.handleTabTap(3);assert.equal(tops,1);assert.equal(page.myPosts.length,212);
});
test('visible profiles automatically load every page without a second count request',async()=>{
  for (const mine of [true,false]) {
    const {page,api,jobs}=profiles();
    page.screen=mine?'main':'user';page.activeTab=3;
    let calls=0;
    api.getUserPosts=async(name,limit,key)=>{
      calls++;
      const start=key?.offset??0, end=Math.min(start+20,212);
      return {posts:rows(start,end-start),loadMoreKey:end===212?null:{offset:end}};
    };
    if(mine)await page.loadMyPosts('a',true);else await page.loadUserPosts('b',true);
    for(let i=0;i<12 && jobs.size;i++){
      const fn=jobs.get(page.pagingTimer);jobs.delete(page.pagingTimer);fn();await new Promise(setImmediate);
    }
    assert.equal(page[mine?'myPosts':'userPosts'].length,212);
    assert.equal(jobs.size,0);assert.equal(calls,11);
    assert.equal(page.postCountText(500,212,false,false),'212');
  }
  assert.doesNotMatch(index,/统计总数|countPosts\(|myPreviewPages/);
});
test('switching tabs cancels scheduled loads and cursor cycles stop',async()=>{
  const {page,api,jobs}=profiles();page.activeTab=3;
  let calls=0;
  api.getUserPosts=async()=>({posts:rows(calls++,1),loadMoreKey:{offset:calls%2}});
  await page.loadMyPosts('a',true);
  assert.equal(jobs.size,1);
  page.discoverLoaded=true;page.switchTab(1);assert.equal(jobs.size,0);
  page.switchTab(3);assert.equal(jobs.size,1);
  for(let i=0;i<2;i++){
    const fn=jobs.get(page.pagingTimer);jobs.delete(page.pagingTimer);fn();await new Promise(setImmediate);
  }
  assert.equal(calls,3);assert.equal(page.myPostsFailed,true);assert.equal(jobs.size,0);
});
test('offline state retains existing cards and reconnect never resends SMS',async()=>{
  const {page,api,connection}=fixture();
  let sends=0, reads=0; api.sendSmsCode=async()=>sends++;
  Object.assign(page,{screen:'main',profile:{username:'a'},activeTab:0,feed:rows(0,4),notices:[{}],
    storiesLoaded:true,loadFeed:()=>reads++});
  connection.hasDefaultNetSync=()=>false;
  page.checkNetwork(false);assert.equal(page.offline,true);
  assert.equal(page.emptyOfflineTab(),false);await page.sendSms();assert.equal(sends,0);
  connection.hasDefaultNetSync=()=>true;page.checkNetwork(false);assert.equal(reads,0);
  page.feed=[];page.offline=true;assert.equal(page.emptyOfflineTab(),true);
  page.checkNetwork(false);page.checkNetwork(false);assert.equal(reads,1);
  page.screen='login';page.offline=true;page.checkNetwork(false);assert.equal(sends,0);
});
test('SMS respects pasted prefixes, rejects duplicates and starts cooldown only on acceptance',async()=>{
  const {page,api}=fixture();let n=0,finish;
  page.phoneNumber='+86 １３８-0000-0000';
  api.sendSmsCode=async(area,number)=>{
    n++;assert.equal(area,'+86');assert.equal(number,'13800000000');
    await new Promise(r=>finish=r);throw Error('请求次数过多');
  };
  const task=page.sendSms();await page.sendSms();assert.equal(n,1);
  finish();await task;assert.equal(page.smsCountdown,0);assert.match(page.smsError,/次数过多/);
  assert.equal(page.localPhone('008613800000000'),'13800000000');
});
function smsFixture(){
  const names=['sendSmsCode','loginWithSmsCode','smsResult','smsToken','errorMessage','parseObject','readTokenFromBody'];
  const svc=runInNewContext(stripTypeScriptTypes('class SMS {\n'+names.map(n=>method(service,n)).join('\n')+'\n}\nnew SMS()'),
    {http:{RequestMethod:{POST:'POST'}},SMS_PATH:'/api/graphql'});
  svc.saveTokens=async(a,r)=>{svc.saved=[a,r]};
  return svc;
}
test('SMS handles HTTP 200 errors, HTML, rate limits and missing action without retrying',async()=>{
  for(const [status,text,msg] of [[200,'<html>',/未确认/],[200,'null',/未确认/],
    [200,'{"errors":[{"message":"需要安全验证"}]}',/额外验证/],[429,'{}',/次数过多/],
    [200,'{"data":{"getSmsCode":{}}}',/未收到/],[200,'{"errors":[{"message":"手机号13800000000有误"}]}',/未确认/]]){
    const svc=smsFixture();let sent=0;
    svc.send=async()=>{sent++;return {status,text,headers:{}}};
    await assert.rejects(svc.sendSmsCode('+86','13800000000'),msg);assert.equal(sent,1);
  }
});
test('SMS requests use separate variables, login accepts mixed cookie and header tokens',async()=>{
  const svc=smsFixture();
  svc.send=async(method,path,body,auth)=>{
    assert.equal(method,'POST');assert.equal(path,'/api/graphql');assert.equal(auth,false);
    assert.equal(body.variables.areaCode,'+86');assert.equal(body.query.includes('13800000000'),false);
    if(body.operationName==='GetSmsCode')return {status:200,headers:{},text:'{"data":{"getSmsCode":{"action":"PHONE_MIX_LOGIN"}}}'};
    assert.equal(body.variables.smsCode,'003120');
    return {status:200,headers:{'x-jike-access-token':'access','set-cookie':'key=1; Path=/, x-jike-refresh-token=abc==; HttpOnly'},
      text:'{"data":{"mixLoginWithPhone":{"isRegister":false}}}'};
  };
  await svc.sendSmsCode('+86','13800000000');await svc.loginWithSmsCode('+86','13800000000','003120');
  assert.deepEqual(svc.saved,['access','abc==']);
});
test('bookmark search supports author, reposted text, link title and clearing',()=>{
  const {page}=fixture();page.bookmarks=[{authorName:'Alex'},{targetContent:'日落'},{linkTitle:'海边'}];
  for (const [q,n] of [['alex',1],['日落',1],['海边',1],['   ',3],['山',0]]) {
    page.bookmarkQuery=q;assert.equal(page.filteredBookmarks().length,n);
  }
});

test('preview accepts HTTP(S) but excludes files, user credentials and malformed authorities',()=>{
  const {env,page}=detailFixture();
  for(const v of ['javascript:alert(1)','file:///data','about:blank','https://u:p@example.org',
    'https://bad\\host/path','https://example.org:65536','https:// missing','data:text/plain,abc','https:///empty']){
    assert.equal(env.isWebAddress(v),false,v);page.openWeb(v);
  }
  assert.equal(page.browserAddress,undefined);
  for(const v of ['http://example.org:8080/a','https://example.com/路径?q=1#entry'])assert.equal(env.isWebAddress(v),true);
});
test('preview uses history first and closes before the underlying settings screen',()=>{
  const {page}=detailFixture();
  page.screen='settings';page.openWeb('https://example.org/');
  let steps=1;
  page.browserController={accessBackward:()=>steps>0,backward:()=>steps--};
  assert.equal(page.onBackPress(),true);
  assert.equal(steps,0);assert.ok(page.browserAddress);
  assert.equal(page.onBackPress(),true);
  assert.equal(page.browserAddress,'');assert.equal(page.browserController,null);assert.equal(page.screen,'settings');
});
test('preview can close before web controller attaches or after renderer failure',()=>{
  const {page}=detailFixture();
  page.openWeb('https://example.org/');page.browserBack();assert.equal(page.browserAddress,'');
  page.openWeb('https://example.org/');page.browserController={accessBackward(){throw Error('gone')}};
  page.browserBack();assert.equal(page.browserAddress,'');
});
test('single titled link replaces a repeated address and keeps the source text intact',()=>{
  const {env,page}=detailFixture();
  const content='请看 https://example.org/a?q=2 https://example.org/a?q=2';
  const post=env.toPostUi({content,linkInfo:{title:'原文链接',linkUrl:'https://example.org/a?q=2'}});
  const body=page.postBody(post,false);
  assert.equal(body.text,'请看');assert.equal(post.content,content);
  assert.equal(body.links.length,1);assert.equal(body.links[0].label,'原文链接');
  assert.equal(body.links[0].address,'https://example.org/a?q=2');
});
test('bare links support multiple destinations, queries, punctuation and balanced parentheses',()=>{
  const {env}=detailFixture();
  const body=env.compactBody('https://a.org/word_(A)。 https://b.net/?q=1#two，结束');
  assert.equal(body.links.length,2);assert.equal(body.links[0].address,'https://a.org/word_(A)');
  assert.equal(body.links[1].label,'b.net');assert.equal(body.links[1].address,'https://b.net/?q=1#two');
  assert.ok(body.text.endsWith('结束'));
  assert.equal(env.compactBody('https://a.org/v.mp4','','','https://a.org/v.mp4').links.length,0);
});
test('a quoted link belongs to the original author and appears once',()=>{
  const {env,page}=detailFixture();
  const p=env.toPostUi({content:'转发',target:{id:'a',content:'https://example.org/',linkInfo:{title:'详情',url:'https://example.org/'}}});
  assert.equal(page.postBody(p,false).links.length,0);
  const quote=page.postBody(p,true);assert.equal(quote.links.length,1);
  assert.equal(quote.links[0].label,'详情');assert.equal(quote.text,'');
});
test('repost opens original author and keeps the avatar when the detail omits it',async()=>{
  const {env,page,api}=detailFixture();
  const p=env.toPostUi({id:'r',user:{username:'other',profileImageUrl:'wrong'},target:{id:'post',user:{username:'alice',screenName:'Alice',avatarImage:{smallPicUrl:'right'}}}});
  page.findPostById=()=>null;page.openDetail=(v,scope)=>{page.detail=v;page.detailSourceScope=scope};
  page.openOriginal(p);assert.equal(page.detail.avatarUrl,'right');assert.equal(page.detail.id,'post');
  api.getPostDetail=async()=>env.toPostUi({id:'post',user:{username:'alice'}});
  await page.loadDetail(2,true);
  assert.equal(page.detail.avatarUrl,'right');assert.equal(page.detail.authorUsername,'alice');
  assert.equal(page.detail.authorName,'Alice');
});
test('fresh author identity overrides stale metadata, never borrows a different avatar',async()=>{
  const {env,page,api}=detailFixture();
  page.detail=env.toPostUi({id:'post',user:{username:'old',profileImageUrl:'wrong'}});
  api.getPostDetail=async()=>env.toPostUi({id:'post',user:{username:'new'}});
  await page.loadDetail(2,true);assert.equal(page.detail.avatarUrl,'');
});
test('profile lookup fills missing avatars only while still viewing the same original',async()=>{
  const {env,page,api}=detailFixture();
  page.detail=env.toPostUi({id:'post',user:{username:'alice'}});
  api.getProfile=async()=>({username:'alice',avatarUrl:'correct'});
  await page.fillAuthorAvatar(2,'post','alice');assert.equal(page.detail.avatarUrl,'correct');
  page.detail.avatarUrl='';const task=page.fillAuthorAvatar(2,'post','alice');
  page.detailReqSeq++;await task;assert.equal(page.detail.avatarUrl,'');
});

test('底栏：只在切换页面时触发五段回弹和指南针旋转，关闭动画后不触发',()=>{
  const {page}=fixture();
  let runs=0;
  Object.assign(page,{activeTab:0,discoverLoaded:true,discoverPosts:[],animEnabled:true,
    getUIContext:()=>({keyframeAnimateTo(_,frames){
      runs++;
      assert.equal(frames.reduce((n,f)=>n+f.duration,0),530);
      assert.deepEqual(Array.from(frames,f=>{
        f.event();
        assert.equal(page.tabPulses[0],0);
        return [page.tabPulses[1],page.tabOrbit];
      }),[[-0.32,-18],[1,306],[-0.52,382],[0.24,353],[0,360]]);
    }})});
  page.switchTab(1);page.switchTab(1);
  assert.equal(runs,1);
  page.animEnabled=false;page.feed=[{}];page.storiesLoaded=true;page.switchTab(0);
  assert.equal(runs,1);
  assert.deepEqual([...page.tabPulses],[0,0,0,0]);
  page.animEnabled=true;
  for(const index of [2,3]){
    page.activeTab=index;
    page.getUIContext=()=>({keyframeAnimateTo(_,frames){
      for (const frame of frames){
        frame.event();
        assert.equal(page.tabOrbit,0);
        assert.ok(page.tabPulses.every((n,i)=>i===index||n===0));
      }
    }});
    page.animateSelectedTab();
  }
});

test('评论：按原始时间和点赞数排序，保留回复、不打乱源数据、无时间排后',()=>{
  const {page,env}=detailFixture();
  const old=env.toCommentUi({id:'old',createdAt:'2026-12-10T01:00:00Z',likeCount:10,replies:[{id:'r'}]});
  const recent=env.toCommentUi({id:'new',createdAt:'2026-12-12T01:00:00Z',likeCount:2});
  const unknown=env.toCommentUi({id:'?',createdAt:'invalid',likeCount:2});
  const rows=[unknown,old,recent];
  assert.equal(page.sortedComments(rows,'TIME').map(c=>c.id).join(','),'new,old,?');
  assert.equal(page.sortedComments(rows,'LIKES').map(c=>c.id).join(','),'old,new,?');
  assert.equal(rows[0].id,'?');
  page.detailComments=rows;
  page.applyCommentLikeById('old',true);
  assert.equal(page.detailComments[1].createdMillis,Date.parse('2026-12-10T01:00:00Z'));
  assert.equal(page.detailComments[1].replies[0].id,'r');
  page.detailHasMoreComments=false;
  page.selectCommentOrder('TIME',false);
  assert.equal(page.detailOrder,'TIME');
  assert.equal(page.commentsSeq,0);
});

test('评论：更换排序从首屏加载，忽略上一个顺序的分页回包，继续使用新游标',async()=>{
  const {page,api}=detailFixture(),pending=Promise.withResolvers(),requests=[];
  Object.assign(page,{commentCursor:'old',detailHasMoreComments:true,detailComments:[{id:'old'}]});
  api.getComments=async(id,key,type,order)=>{
    requests.push([key,order]);
    if(key==='old')return pending.promise;
    return {comments:[{id:key || 'recent'}],loadMoreKey:key?null:'next'};
  };
  const old=page.loadMoreComments();
  await page.reloadComments('TIME');
  pending.resolve({comments:[{id:'stale'}],loadMoreKey:'bad'});
  await old;
  await page.loadMoreComments();
  assert.deepEqual(requests,[['old','LIKES'],[null,'TIME'],['next','TIME']]);
  assert.equal(page.detailComments.map(c=>c.id).join(','),'recent,next');
  assert.equal(page.sortingComments,false);
});

test('评论：切换排序失败时保留旧列表、游标和选中状态',async()=>{
  const {page,api}=detailFixture();
  Object.assign(page,{commentCursor:'old',detailHasMoreComments:true,detailComments:[{id:'keep'}]});
  api.getComments=async()=>{throw Error('offline')};
  await page.reloadComments('TIME');
  assert.equal(page.detailOrder,'LIKES');
  assert.equal(page.commentCursor,'old');
  assert.equal(page.detailComments[0].id,'keep');
  assert.equal(page.sortingComments,false);
});

test('长链接、播客封面和标题来源，拒绝非 https 封面',()=>{
  const {env}=detailFixture();
  const address='https://www.xiaoyuzhoufm.com/episode/123';
  const card=env.pageCard(address,'<meta property="og:title" content="A &amp; B"><meta content="https://cdn.example.org/a.jpg" property="og:image">');
  assert.equal(card.label,'A & B');assert.equal(card.source,'播客');
  assert.equal(card.cover,'https://cdn.example.org/a.jpg');
  assert.equal(env.mediaSite('https://music.163.com/song?id=1'),'音乐');
  assert.equal(env.mediaSite('https://music.163.com.evil.example'),'');
  assert.equal(env.pageCard(address,'<meta property="og:image" content="file:///x">').cover,'');
  const p=env.toPostUi({content:address,urlsInText:[{url:address,title:'标题',coverUrl:'//cdn.example.org/a.jpg'}]});
  assert.equal(p.linkImage,card.cover);assert.equal(p.linkTitle,'标题');
});
test('评论及回复提及绑定真实账号，保留带空格昵称，排除邮箱',()=>{
  const {env}=detailFixture();
  const c=env.toCommentUi({content:'你好 @小 蓝，email@example.org @abc',mentionUsers:[{screenName:'小 蓝',username:'real'}],
    replies:[{id:'r',content:'@女孩',targetUsers:[{id:'target',screenName:'女孩'}]}]});
  const pieces=env.commentPieces(c.content,c.mentions);
  assert.equal(pieces.map(p=>p.value).join(''),c.content);
  assert.equal(pieces.filter(p=>p.mention).length,2);
  assert.equal(pieces[1].username,'real');
  assert.equal(c.replies[0].mentions[0].username,'target');
});
test('原动态的头像、互动数和封面独立于转发者',()=>{
  const {env,page}=detailFixture();
  const p=env.toPostUi({likeCount:99,user:{profileImageUrl:'other'},target:{id:'p',likeCount:0,commentCount:8,repostCount:2,
    user:{profileImageUrl:'orig'},linkInfo:{url:'https://a.org',imageUrl:'https://a.org/image'}}});
  assert.deepEqual([p.targetAvatarUrl,p.targetLikeCount,p.targetCommentCount,p.targetRepostCount],['orig',0,8,2]);
  assert.equal(page.postBody(p,true).links[0].cover,'https://a.org/image');
});
test('圈子和个人资料读取公开字段，缺失字段留空',()=>{
  const {env}=detailFixture();
  const topic=env.toTopicUi({id:'t',content:'摄影',intro:'简介',squarePicture:{picUrl:'https://example.org/icon'},subscribersCount:700});
  assert.deepEqual([topic.briefIntro,topic.followersCount,topic.picture],['简介',700,'https://example.org/icon']);
  const u=env.toUserUi({id:'u',city:'武汉',createdAt:'2023-11-02T10:00:00Z',verifyMessage:'摄影师'});
  assert.deepEqual([u.location,u.joined,u.verifiedText],['武汉','2023.11','摄影师']);
  assert.equal(env.toUserUi({}).joined,'');
});
test('视频依次尝试多个不同地址，失败后更新一次详情，再失败允许手工重试',async()=>{
  const {env,page,api}=detailFixture();
  page.videoRequest=0;
  const p=env.toPostUi({id:'p',video:{mp4Url:'//example.org/a.mp4',playUrl:'https://example.org/a.mp4',hlsUrl:'https://example.org/b.m3u8'}});
  assert.equal(p.videoSources.length,2);
  let refreshed=0;
  api.getPostDetail=async id=>{refreshed++;return {id,videoUrl:'https://example.org/fresh.mp4'}};
  await page.previewVideo(p);
  assert.equal(page.videoSource,'https://example.org/a.mp4');
  await page.nextVideoSource();assert.equal(page.videoSource,'https://example.org/b.m3u8');
  await page.nextVideoSource();assert.equal(page.videoSource,'https://example.org/fresh.mp4');
  await page.nextVideoSource();assert.match(page.videoError,/无法播放/);
  assert.equal(refreshed,1);page.retryVideo();
  assert.equal(page.videoSource,'https://example.org/a.mp4');
  page.closeVideo();assert.equal(page.videoSource,'');
});

test('动态和引用分别保留提及头像及账号，不把邮箱当作提及',()=>{
  const {env,page}=detailFixture();
  const post=env.toPostUi({content:'你好 @alice！email@example.com',
    mentionUsers:[{username:'alice',screenName:'小 蓝',profileImageUrl:'https://example.com/a.jpg'}],
    target:{content:'@小 蓝',mentionedUsers:[{username:'bob',screenName:'小 蓝',avatarImage:{picUrl:'https://example.com/b.jpg'}}]}});
  for (const quoted of [false,true]) {
    const body=page.postBody(post,quoted);
    const found=env.commentPieces(body.text,body.mentions).filter(x=>x.mention);
    assert.equal(found.length,1);
    assert.equal(found[0].value,'@小 蓝');
    assert.equal(found[0].username,quoted?'bob':'alice');
    assert.equal(found[0].avatar,quoted?'https://example.com/b.jpg':'https://example.com/a.jpg');
  }
  assert.equal(post.content,'你好 @alice！email@example.com');
});
test('正文提及同名不绑定错误账号或头像，缺资料时保留链接',()=>{
  const {env}=detailFixture();
  const pieces=env.commentPieces('@阿蓝 @小白',[{name:'阿蓝',username:'a',avatar:'A'},{name:'阿蓝',username:'b',avatar:'B'}]);
  assert.equal(pieces.filter(p=>p.mention).length,2);
  assert.ok(pieces.every(p=>!p.username&&!p.avatar));
});

test('网页版 urlsInText 的提及保留真实账号、原文和独立分享链接',()=>{
  const {env,page}=detailFixture();
  const mention={originalUrl:'https://t.okjike.com/a',url:'jike://user/real-a?from=feed',type:'mention',title:'同名'};
  const other={originalUrl:'@老昵称',url:'https://web.okjike.com/u/real-b/',type:'MENTION',title:'@同名'};
  const link={originalUrl:'https://example.org/article',type:'link',title:'文章'};
  const raw='你好 '+mention.originalUrl+' 和 @老昵称\n下一段 '+link.originalUrl;
  const post=env.toPostUi({content:raw,urlsInText:[mention,other,link],target:{content:'@老昵称',urlsInText:[other]}});
  assert.equal(post.content,raw);
  const body=page.postBody(post,false);
  assert.equal(body.links.length,1);assert.equal(body.links[0].label,'文章');
  const pieces=env.commentPieces(body.text,body.mentions);
  assert.deepEqual(Array.from(pieces.filter(p=>p.mention),p=>p.username),['real-a','real-b']);
  assert.equal(pieces.filter(p=>p.gap).length,1);
  const quote=page.postBody(post,true);assert.equal(quote.links.length,0);
  assert.equal(env.commentPieces(quote.text,quote.mentions)[0].username,'real-b');
  const c=env.toCommentUi({content:mention.originalUrl,urlsInText:[mention]});
  assert.equal(c.mentions[0].username,'real-a');assert.equal(c.linkUrl,'');
});

test('资料写入使用当前账号接口，省略未改字段，允许清空简介',async()=>{
  const {env}=detailFixture();
  const service=new env.Service(),requests=[];
  service.authed=async(method,path,body)=>{requests.push([method,path,{...body}]);return {status:200}};
  service.ensureOk=r=>assert.equal(r.status,200);
  await service.editProfile(undefined,undefined);
  await service.editProfile('新名字',undefined);
  await service.editProfile(undefined,'');
  assert.deepEqual(requests,[['POST','/1.0/users/editProfile',{screenName:'新名字'}],['POST','/1.0/users/editProfile',{bio:''}]]);
});
