// node --test tests/*.mjs (Node 24). Exercise the production handlers with deterministic I/O.
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import {runInNewContext} from 'node:vm';

const src = readFileSync(new URL('../entry/src/main/ets/pages/Index.ets',import.meta.url),'utf8').replaceAll('\r','');
function method(name) {
  const start=src.search(new RegExp('^  (?:private )?(?:async )?'+name+'\\(','m'));
  assert.ok(start>=0,name);
  return src.slice(start,src.indexOf('\n  }',start)+4);
}
const names = [
  'hasNextPage','loadTopic','loadUserList','loadDiscover','shuffleTopics','shufflePosts','extractDiscoverTopics',
  'loadNotifications','filteredNotices','switchNoticeCategory','noticeEmptyText','refreshNotices','refreshDiscover',
  'refreshMe','refreshProfile','refreshCurrentUser','toggleFollow','closeVisitors','loadVisitors','closeSearch',
  'closeUserList','closeUser','closeDetail','closeTopic','closeTopLayer','handleScreenBack','onBackPress',
  'dismissTopicPicker','openTopicPicker','searchComposeTopics','selectComposeTopic','clearComposeTopic',
  'saveComposeDraft','clearComposeDraft','rememberRecentTopic','submitPost','pickComposeImages','removeComposeImage',
  'submitStory','openRepost','closeRepost','submitRepost','toggleBookmark','bookmarkPhotos','fillSavedPhotos','setStoryAuthor','switchStoryGroup','isSaved','filteredBookmarks',
  'confirmPhotoSave','saveAccountProfile','visitMention','startAvatarMove','cancelAvatarMove','changeProfileField','closeProfileEditor','initComposeState','albumUrls','albumRows','personalTopics','recommendedTopics','selectMeSection','navigationMaterial','surfaceBlur','applyTheme','applyAccent','resetSettings',
  'setShowStories','setAutoHideBar','previewWindow','previewThumbAt','previewStripPad','previewStripOffset',
  'targetTransform','revealPreview','finishPreview','closePreview','longPhotoHeight','recordPhotoSize','applyPreviewPan','commitPreviewIndex','previewJumpTo','settlePreviewSwipe','openFromThumb','toggleLikeItem','toggleCommentLike',
  'commentType','applyCommentLikeById','replyTo','loadActiveStoryComments','toggleStoryLike','changeStory','cancelCompose','confirmLogout','copyText','appVersion','copyStory','doSearch','saveSearches','supplementSearchTopics','openSearch','openSharedLink','closeStorySheet'
];
const webTools=readFileSync(new URL('../entry/src/main/ets/util/WebLinks.ets',import.meta.url),'utf8').replaceAll('export ','');
const code=stripTypeScriptTypes(webTools+'\nclass Page {\n'+names.map(method).join('\n')+'\n}\nPage');
const tick=()=>new Promise(resolve=>setImmediate(resolve));
function fixture() {
  const api={}, timers=[], messages=[], values=new Map(), settings={}, animations=[];
  const storage={
    putSync:(k,v)=>values.set(k,v), deleteSync:k=>values.delete(k),
    async get(k,d){return values.get(k)??d},async put(k,v){values.set(k,v)},async flush(){}
  };
  const Page=runInNewContext(code,{
    ScrollAlign:{START:0},LengthMetrics:{vp:value=>value},Color:{White:'#FFFFFF'},BlurStyle:{NONE:0,COMPONENT_THIN:1,COMPONENT_REGULAR:2,COMPONENT_ULTRA_THICK:3},
    uiMaterial:{ImmersiveStyle:{ULTRA_THIN:0,REGULAR:2,ULTRA_THICK:4},ImmersiveMaterial:class{constructor(options){Object.assign(this,options)}}},
    bundleManager:{BundleFlag:{GET_BUNDLE_INFO_DEFAULT:0},getBundleInfoForSelfSync:()=>({versionName:'9.1.7'})},
    pasteboard:{createData:(_,v)=>v,getSystemPasteboard:()=>({setData:v=>api.copy(v)})},
    NextFrame:class{constructor(cb){this.run=cb}},curves:{interpolatingSpring:()=>1},
    JikeApi:{get:()=>api}, setTimeout:fn=>timers.push(fn), clearTimeout(){}, Curve:{FastOutSlowIn:1},
    toPostUi:p=>p,copyUserUi:p=>({...p}),copyPost:p=>({...p}),emptyPostUi:()=>({}),
    preferences:{getPreferences:async()=>storage},
    photoAccessHelper:{PhotoViewMIMETypes:{IMAGE_TYPE:1},PhotoSelectOptions:class{},
      PhotoViewPicker:class{select(opts){return api.pick(opts)}}}
  });
  const page=Object.assign(new Page(),{
    screen:'main',activeTab:3,screenStack:['main'],resumes:[],sessionEpoch:1,animEnabled:false,
    pendingStoryLikes:new Set(),
    discoverCursors:new Set(),noticeCursors:new Set(),topicCursors:new Set(),userListCursors:new Set(),
    discoverSeq:0,topicReqSeq:1,userReqSeq:1,userPostsSeq:0,userListSeq:1,visitorReqSeq:1,detailReqSeq:1,
    searchSeq:1,composeTopicSearchSeq:1,profileSeq:0,profile:{},userProfile:{username:'u',followerCount:4},
    discoverPosts:[],notices:[],topicPosts:[],userListUsers:[],userListUsername:'u',topicId:'t',
    discoverSource:{setItems(){}},refreshUnread(){},accountKey:'one',composePrefs:storage,
    preferencesReady:Promise.resolve(),draftWrites:Promise.resolve(true),recentTopics:[],recentSearches:[],bookmarks:[],
    composeText:'',composeTopicId:'',composeTopicName:'',composeImages:[],composeTopicResults:[],
    postLikeBusyIds:new Set(),commentLikeBusyIds:new Set(),previewSequence:1,storyCommentsSeq:0,storyCommentCursors:new Set(),fetchingSaved:new Set(),
    accentInk:()=>"",loadVisitorHistory(){},recordProfileVisitor(){},blurInput(){},resetBar(){},resetFeedHeader(){},
    updateSystemBars(){},initGlass(){},toast:v=>messages.push(v),persistSetting:(k,v)=>settings[k]=v,
    getUIContext:()=>({getHostContext:()=>({}),animateTo:(o,f)=>{f();animations.push(o.onFinish)},
      getPromptAction:()=>({showDialog:async()=>({index:api.choice})})})
  });
  return {page,api,values,settings,messages,animations,finish:()=>timers.splice(0).forEach(fn=>fn())};
}

for (const [label,load,apiName,field,list,more,kind] of [
  ['发现','loadDiscover','getRecommendFeed','posts','discoverPosts','discoverHasMore'],
  ['圈子','loadTopic','getTopicFeed','posts','topicPosts','topicHasMore'],
  ['通知','loadNotifications','getNotifications','items','notices','noticesHasMore'],
  ['关注列表','loadUserList','getUserFollowingList','users','userListUsers','userListHasMore','following'],
  ['粉丝列表','loadUserList','getUserFollowerList','users','userListUsers','userListHasMore','follower']
]) {
  test(label+'：首屏与跨页去重，循环游标终止，重新刷新可恢复',async()=>{
    const {page,api}=fixture();
    page.userListKind=kind;
    let n=0;
    api[apiName]=async(...args)=>{
      const i=n++;
      assert.deepEqual(args.at(-1),[null,{p:1},{p:2},null][i]);
      const row={id:String(i),username:'u'+i};
      return {[field]:[row,row,{id:'0',username:'u0'}],loadMoreKey:{p:i===1?2:1}};
    };
    await page[load](true);
    assert.equal(page[list].length,1);
    await page[load](false);
    await page[load](false);
    assert.equal(page[list].length,3);
    assert.equal(page[more],false);
    await page[load](false);
    assert.equal(n,3);
    await page[load](true);
    assert.equal(page[more],true);
  });
  test(label+'：并发触底只请求一次，加载失败可用原游标重试',async()=>{
    const {page,api}=fixture();
    page.userListKind=kind;
    const seen=[];
    const wait=Promise.withResolvers();
    api[apiName]=async(...args)=>{
      seen.push(args.at(-1));
      if(seen.length===2)return wait.promise;
      return {[field]:[{id:String(seen.length)}],loadMoreKey:seen.length===1?'next':null};
    };
    await page[load](true);
    const active=page[load](false);
    await page[load](false);
    wait.reject(Error('offline'));
    await active;
    assert.equal(page[list].length,1);
    assert.equal(page[more],true);
    await page[load](false);
    assert.deepEqual(seen,[null,'next','next']);
    assert.equal(page[list].length,2);
    assert.equal(page[more],false);
  });
}
test('通知：五个分类及空提示，重复点击不重置滚动位置',()=>{
  const {page}=fixture();
  page.notices=['comment','like','mention','follow','other'].map(kind=>({kind}));
  let scrolls=0;
  page.noticeScroller={scrollToIndex:()=>scrolls++};
  for(const kind of ['all','comment','like','mention','follow']){
    page.switchNoticeCategory(kind);
    page.switchNoticeCategory(kind);
    const result=page.filteredNotices();
    assert.equal(result.length,kind==='all'?5:1);
    if(kind!=='all')assert.equal(result[0].kind,kind);
    assert.ok(page.noticeEmptyText());
  }
  assert.equal(scrolls,5);
});
for(const [refresh,load,flag] of [
  ['refreshDiscover','loadDiscover','discoverRefreshing'],['refreshNotices','loadNotifications','noticesRefreshing'],
  ['refreshMe','refreshProfile','meRefreshing']
]){
  test(refresh+'：手势去重，旧账号定时器不关闭新账号刷新',async()=>{
    const {page,finish}=fixture();
    let calls=0;
    page[load]=async()=>calls++;
    await Promise.all([page[refresh](),page[refresh]()]);
    assert.equal(calls,1);
    page.sessionEpoch++;
    finish();
    assert.equal(page[flag],true);
    page[flag]=false;
    await page[refresh]();
    finish();
    assert.equal(page[flag],false);
  });
}
test('我：刷新资料后仅请求一次动态，等待动态完成再收起',async()=>{
  const {page,api,finish}=fixture(),wait=Promise.withResolvers();
  api.getProfile=async()=>({id:'one',username:'me'});
  let calls=0;
  page.loadMyPosts=()=>{calls++;return wait.promise};
  const active=page.refreshMe();
  await tick();finish();
  assert.equal(page.meRefreshing,true);
  wait.resolve();await active;finish();
  assert.equal(page.meRefreshing,false);
  assert.equal(calls,1);
});
test('他人主页：同名页面重进后旧资料不能回填或提前解锁',async()=>{
  const {page,api,finish}=fixture(),wait=Promise.withResolvers();
  page.screen='user';
  api.getProfile=()=>wait.promise;
  const active=page.refreshCurrentUser();
  page.userReqSeq++;
  wait.resolve({username:'u',screenName:'stale'});
  await active;finish();
  assert.equal(page.userProfile.screenName,undefined);
  assert.equal(page.userRefreshing,true);
});
test('关注/取消：请求失败恢复粉丝数，双击互斥，取消不产生负数',async()=>{
  const {page,api}=fixture();
  let calls=0;
  page.userProfile.following=false;
  api.followUser=async()=>{calls++;throw Error('offline')};
  await Promise.all([page.toggleFollow(),page.toggleFollow()]);
  assert.equal(calls,1);
  assert.equal(page.userProfile.followerCount,4);
  assert.equal(page.userProfile.following,false);
  Object.assign(page.userProfile,{following:true,followerCount:0});
  api.unfollowUser=async()=>{};
  await page.toggleFollow();
  assert.equal(page.userProfile.followerCount,0);
  assert.equal(page.userProfile.following,false);
});
test('逐层手势返回：圈子、详情、主页、粉丝、访客、搜索、设置',()=>{
  for(const layers of [['topic','detail','user','userList'],['visitors','user'],['search','detail','topic']]){
    const {page}=fixture();
    page.screenStack=['main',...layers];
    page.screen=layers.at(-1);
    for(let i=layers.length-1;i>=0;i--){
      assert.equal(page.onBackPress(),true);
      assert.equal(page.screen,layers[i-1]??'main');
    }
    page.screen='settings';
    assert.equal(page.onBackPress(),true);
    assert.equal(page.screen,'main');
    page.activeTab=0;
    assert.equal(page.onBackPress(),false);
  }
});
test('返回手势优先处理视频、看图、选圈、状态评论、状态编辑、状态和转发',()=>{
  for(const [key,fn] of Object.entries({videoOpen:'closeVideo',previewOpen:'closePreview',composeTopicPickerOpen:'dismissTopicPicker',
    storyComposeOpen:'cancelStoryCompose',storyOpen:'closeStory',repostOpen:'cancelRepost',storySheetMode:'closeStorySheet'})){
    const {page}=fixture();
    page.screen='settings';
    page.storyOpen=key==='storySheetMode';
    page.storySheetMode='';
    page[key]=key==='storySheetMode'?'comments':true;
    let calls=0;
    page[fn]=()=>calls++;
    assert.equal(page.onBackPress(),true);
    assert.equal(calls,1,key);
    assert.equal(page.screen,'settings');
  }
});
test('访客：离开后迟到的资料不会覆盖当前账号',async()=>{
  const {page,api}=fixture(),wait=Promise.withResolvers();
  Object.assign(page,{screen:'visitors',screenStack:['main','visitors']});
  api.getProfile=()=>wait.promise;
  const active=page.loadVisitors(1);
  await tick();
  page.closeVisitors();
  wait.resolve({id:'stale'});
  await active;
  assert.equal(page.profile.id,undefined);
  assert.equal(page.visitorLoading,false);
});
test('选圈：连点、选择、清除、重新打开与旧结果隔离',async()=>{
  const {page,api,values}=fixture(),wait=Promise.withResolvers();
  page.openTopicPicker();
  page.composeTopicKeyword='摄影';
  let requests=0;
  api.searchTopics=()=>{requests++;return wait.promise};
  const first=page.searchComposeTopics();
  await page.searchComposeTopics();
  assert.equal(requests,1);
  page.selectComposeTopic('a','相机');
  await page.draftWrites;
  assert.equal(values.get('draft_topic_name'),'相机');
  page.openTopicPicker();
  wait.resolve([{id:'old'}]);
  await first;
  assert.equal(page.composeTopicResults.length,0);
  page.clearComposeTopic();
  await page.draftWrites;
  assert.equal(values.get('draft_topic_id'),'');
  assert.equal(page.composeTopicPickerOpen,false);
});
test('草稿：多次编辑后清空不会被旧保存覆盖',async()=>{
  const {page,values}=fixture();
  page.composeText='草稿';
  page.saveComposeDraft();
  page.composeText='更新';
  page.saveComposeDraft();
  page.clearComposeDraft();
  await page.draftWrites;
  assert.equal(values.get('draft_text'),'');
});
for(const [choice,title] of ['继续编辑','保存草稿','放弃'].entries()){
  test('取消发布：'+title,async()=>{
    const {page,api,values}=fixture();
    api.choice=choice;
    Object.assign(page,{screen:'compose',composeText:'draft',composeImages:['a'],accentInk:()=>''});
    page.cancelCompose();await tick();
    assert.equal(page.screen,choice===0?'compose':'main');
    assert.equal(page.composeImages.length,choice===0?1:0);
    assert.equal(page.composeText,choice===2?'':'draft');
    if(choice!==0)assert.equal(values.get('draft_text'),choice===2?'':'draft');
  });
}
test('图片：选图去重、九张限制、移除中间一张，满额不再次拉起选择器',async()=>{
  const {page,api}=fixture();
  page.screen='compose';
  page.composeImages=['0'];
  let calls=0;
  api.pick=async opts=>{calls++;assert.equal(opts.maxSelectNumber,8);return {photoUris:Array.from('0123456789')}};
  await page.pickComposeImages();
  await page.pickComposeImages();
  assert.equal(calls,1);
  assert.equal(page.composeImages.join(''),'012345678');
  page.removeComposeImage(3);
  assert.equal(page.composeImages.join(''),'01245678');
});
test('发动态：空白拦截，上传失败保留草稿，重试一次并记录圈子',async()=>{
  const {page,api}=fixture(),called=[];
  page.screen='compose';
  api.createPost=async(...args)=>called.push(args);
  page.loadFeed=()=>{};
  await page.submitPost();
  assert.equal(called.length,0);
  Object.assign(page,{composeText:' hello ',composeTopicId:'a',composeTopicName:'风景',composeImages:['a','b']});
  api.uploadImage=async()=>{throw Error('offline')};
  await page.submitPost();
  assert.equal(page.composeText,' hello ');
  assert.equal(page.composeImages.length,2);
  api.uploadImage=async uri=>'key-'+uri;
  await Promise.all([page.submitPost(),page.submitPost()]);
  assert.equal(JSON.stringify(called),JSON.stringify([['hello','a',['key-a','key-b']]]));
  assert.equal(page.recentTopics[0].id,'a');
  assert.equal(page.screen,'main');
  assert.equal(page.composeImages.length,0);
});
test('切换账号：旧上传不能继续发布动态或状态',async()=>{
  const {page,api}=fixture(),wait=Promise.withResolvers();
  Object.assign(page,{composeImages:['a'],storyComposeUri:'a'});
  api.uploadImage=api.uploadStoryImage=()=>wait.promise;
  let calls=0;
  api.createPost=api.createStory=async()=>calls++;
  const active=[page.submitPost(),page.submitStory()];
  page.sessionEpoch++;
  wait.resolve('key');
  await Promise.all(active);
  assert.equal(calls,0);
});
test('状态：发布失败保留图文，重试成功关闭并刷新',async()=>{
  const {page,api}=fixture();
  Object.assign(page,{storyComposeOpen:true,storyComposeUri:'img',storyComposeText:'caption'});
  api.uploadStoryImage=async()=> 'key';
  api.createStory=async()=>{throw Error('failed')};
  await page.submitStory();
  assert.equal(page.storyComposeUri,'img');
  assert.equal(page.storyPublishing,false);
  let sent,refresh=0;
  api.createStory=async(...args)=>{sent=args};
  page.loadStories=()=>refresh++;
  await page.submitStory();
  assert.deepEqual(sent,['key','caption']);
  assert.equal(page.storyComposeOpen,false);
  assert.equal(refresh,1);
});
test('转发：无正文转发仍按类型提交，失败保留文本，重试成功仅发一次',async()=>{
  const {page,api}=fixture();
  page.openRepost({id:'p',type:'REPOST',targetAuthorName:'',targetContent:''});
  page.repostText=' hello ';
  page.findPostById=()=>null;
  api.repostPost=async()=>{throw Error('failed')};
  await page.submitRepost();
  assert.equal(page.repostText,' hello ');
  const sent=[];
  api.repostPost=async(...args)=>sent.push(args);
  await Promise.all([page.submitRepost(),page.submitRepost()]);
  assert.deepEqual(sent,[['p','hello','REPOST']]);
  assert.equal(page.repostOpen,false);
});
test('收藏：重启后可搜索正文、原文和链接标题，兼容四字段旧记录和损坏记录',async()=>{
  const {page,values}=fixture();
  await page.toggleBookmark({id:'a',type:'REPOST',authorName:'Amy',content:'abc',targetContent:'原文',linkTitle:'风景'});
  values.get('bookmarks_v1').push('broken',JSON.stringify(['b','ORIGINAL_POST','旧用户','旧收藏']));
  page.bookmarks=[];
  await page.initComposeState('one',1);
  for(const query of ['amy','ABC','原文','风景','旧收藏']){
    page.bookmarkQuery=query;
    assert.equal(page.filteredBookmarks().length,1,query);
  }
  assert.equal(page.bookmarks.length,2);
});
test('收藏：容量上限、保存失败与换账号时不污染当前列表',async()=>{
  const {page,messages}=fixture();
  page.bookmarks=Array.from({length:100},(_,i)=>({id:String(i)}));
  const item={id:'new',type:'ORIGINAL_POST',authorName:'A',content:'text'};
  await page.toggleBookmark(item);
  assert.match(messages[0],/100/);
  page.bookmarks=[];
  page.composePrefs.flush=async()=>{throw Error('full')};
  await page.toggleBookmark(item);
  assert.equal(page.bookmarks.length,0);
  assert.equal(page.bookmarkWriting,false);
  page.composePrefs.flush=async()=>{page.composePrefs=null};
  await page.toggleBookmark(item);
  assert.equal(page.bookmarks.length,0);
});
test('相册与常用圈子：多图顺序、空图过滤、最近使用优先且限八条',()=>{
  const {page}=fixture();
  for(let i=0;i<10;i++)page.rememberRecentTopic(String(i),'t'+i);
  page.rememberRecentTopic('4','常用');
  assert.equal(page.recentTopics.length,8);
  page.myPosts=[{imageUrls:['a','','b'],thumbnailUrls:['tiny','ignored',''],topicId:'4',topicName:'重复'},{imageUrls:['c'],topicId:'x',topicName:'新'}];
  assert.equal(page.albumUrls().join(''),'abc');
  assert.equal(page.albumUrls(true).join(','),'tiny,b,c');
  const topics=page.personalTopics();
  assert.equal(topics.length,9);
  assert.equal(topics[0].content,'常用');
  assert.equal(topics.at(-1).id,'x');
});
test('看图：相邻预载、首尾边界、缩略图回退与快速跳转避免旧动画覆盖',()=>{
  const {page,animations}=fixture();
  page.openPreview=()=>{page.previewOpen=true};
  page.scrollPreviewStrip=()=>{};
  page.pageWidth=300;
  page.openFromThumb('a','p_compose_draft_0',Array.from('abcdefghi'),0,'compose_draft',['tiny']);
  assert.equal(page.previewWindow().join(','),'0,1');
  assert.equal(page.previewThumbAt(0),'tiny');
  assert.equal(page.previewThumbAt(1),'b');
  assert.equal(page.previewStripOffset(0),0);
  assert.ok(page.previewStripOffset(8)>0);
  page.animEnabled=true;
  page.settlePreviewSwipe(1,300);
  page.settlePreviewSwipe(2,300);
  animations[1]();animations[0]();
  assert.equal(page.previewIndex,2);
  assert.equal(page.previewWindow().join(','),'1,2,3');
  page.previewJumpTo(8);page.previewJumpTo(9);
  assert.equal(page.previewKey,'p_compose_draft_8');
  assert.equal(page.previewWindow().join(','),'7,8');
});
test('状态评论：重复页去重、加载失败保留旧评论、按原游标重试',async()=>{
  const {page,api}=fixture();
  Object.assign(page,{storyOpen:true,storySheetMode:'comments',activeStory:()=>({id:'s'})});
  const cursors=[];
  api.getStoryComments=async(id,key)=>{
    cursors.push(key);
    if(cursors.length===2)throw Error('failed');
    return {comments:[{id:'a'},{id:cursors.length===1?'a':'b'}],loadMoreKey:'same'};
  };
  await page.loadActiveStoryComments();
  assert.equal(page.storyComments.length,1);
  await page.loadActiveStoryComments(true);
  assert.equal(page.storyCommentsError,'failed');
  assert.equal(page.storyComments.length,1);
  await page.loadActiveStoryComments(true);
  assert.equal(page.storyComments.length,2);
  assert.equal(page.storyCommentsHasMore,false);
  assert.deepEqual(cursors,[null,'same','same']);
});
test('状态评论：同一条状态关闭再打开，旧响应不能结束新请求',async()=>{
  const {page,api}=fixture(),a=Promise.withResolvers(),b=Promise.withResolvers();
  Object.assign(page,{storyOpen:true,storySheetMode:'comments',activeStory:()=>({id:'s'}),restartStoryTimer(){}});
  api.getStoryComments=()=>a.promise;
  const first=page.loadActiveStoryComments();
  page.closeStorySheet();
  page.storySheetMode='comments';
  api.getStoryComments=()=>b.promise;
  const second=page.loadActiveStoryComments();
  a.resolve({comments:[{id:'old'}],loadMoreKey:null});
  await first;
  assert.equal(page.storyCommentsLoading,true);
  b.resolve({comments:[{id:'new'}],loadMoreKey:null});
  await second;
  assert.equal(page.storyComments[0].id,'new');
  assert.equal(page.storyCommentsLoading,false);
});
test('状态点赞：去重、取消和失败不改计数',async()=>{
  const {page,api}=fixture();
  let story={id:'s',likeCount:0,liked:false},calls=0;
  page.activeStory=()=>story;
  page.applyStoryUpdate=v=>story=v;
  api.likeStory=async()=>calls++;
  await Promise.all([page.toggleStoryLike(),page.toggleStoryLike()]);
  assert.equal(calls,1);assert.equal(story.likeCount,1);
  await page.toggleStoryLike();
  assert.equal(story.likeCount,0);
  api.likeStory=async()=>{throw Error('offline')};
  await page.toggleStoryLike();
  assert.equal(story.liked,false);assert.equal(page.storyLikeBusy,false);
});
test('动态点赞：失败仅回滚赞数，保留同期评论变更',async()=>{
  const {page,api}=fixture(),wait=Promise.withResolvers();
  let post={id:'p',liked:false,likeCount:3,commentCount:5};
  page.findPostById=()=>post;
  page.syncFeedPost=v=>post=v;
  api.likePost=()=>wait.promise;
  const active=page.toggleLikeItem(post);
  assert.equal(post.likeCount,4);
  post.commentCount++;
  wait.reject(Error('offline'));await active;
  assert.deepEqual([post.liked,post.likeCount,post.commentCount],[false,3,6]);
  assert.equal(page.postLikeBusyIds.size,0);
});
test('评论：回复目标、标题回退、发送期间禁止切换、点赞失败回滚',async()=>{
  const {page,api}=fixture();
  page.detail={type:'REPOST'};
  page.detailComments=[{id:'a',liked:false,likeCount:2}];
  page.replyTo(page.detailComments[0]);
  assert.equal(page.replyTargetName,'即友');
  page.commentSending=true;
  page.replyTo({id:'b'});
  assert.equal(page.replyTargetId,'a');
  api.likeComment=async()=>{throw Error('failed')};
  await page.toggleCommentLike('a');
  assert.equal(page.detailComments[0].likeCount,2);
  api.likeComment=async()=>{};
  await page.toggleCommentLike('a');
  assert.equal(page.detailComments[0].likeCount,3);
});
test('长按菜单：复制正文、链接、空文本和剪贴板异常',async()=>{
  const {page,api,messages}=fixture(),copied=[];
  api.copy=async v=>copied.push(v);
  await page.copyText('正文');await page.copyText('https://example.com');await page.copyText('');
  assert.deepEqual(copied,['正文','https://example.com']);
  api.copy=async()=>{throw Error('denied')};
  await page.copyText('abc');
  assert.equal(messages.at(-1),'复制失败');
});
test('分享链接：四类内容直达，未知站内路径不外跳',()=>{
  const {page,messages}=fixture(),routes=[];
  for(const name of ['openDetailById','openTopic','openUser','viewRepost','openWeb'])page[name]=id=>routes.push([name,id]);
  for(const k of ['originalPost','topic','user','repost','other'])page.openSharedLink('https://web.okjike.com/'+k+'/abc?ref=share');
  assert.deepEqual(routes,[['openDetailById','abc'],['openTopic','abc'],['openUser','abc'],['viewRepost','abc']]);
  assert.equal(messages.at(-1),'暂不支持此链接');
});
test('设置：深浅色、两套配色、三档玻璃、阅读开关和恢复默认',()=>{
  const {page,settings}=fixture();
  for(const v of ['system','dark','light']){page.applyTheme(v);assert.equal(settings.theme,v)}
  for(const v of ['forest','yellow']){page.applyAccent(v);assert.equal(settings.accent,v)}
  page.setShowStories(false);page.setAutoHideBar(true);
  assert.equal(settings.showStories,false);assert.equal(settings.autoHideBar,true);
  page.resetSettings();
  assert.deepEqual(settings,{theme:'system',accent:'forest',autoHideBar:false,showStories:true,anim:true});
});
test('设置：关于使用安装包版本，退出登录仅在确认后触发',async()=>{
  const {page,api}=fixture();
  assert.equal(page.appVersion(),'枝间  v9.1.7');
  let count=0;page.doLogout=()=>count++;
  api.choice=0;page.confirmLogout();await tick();assert.equal(count,0);
  api.choice=1;page.confirmLogout();await tick();assert.equal(count,1);
});
test('发布：系统选图期间已退出编辑，迟到的图片不进入草稿',async()=>{
  const {page,api}=fixture(),wait=Promise.withResolvers();
  page.screen='compose';
  api.pick=()=>wait.promise;
  const pending=page.pickComposeImages();
  page.screen='main';
  wait.resolve({photoUris:['photo']});
  await pending;
  assert.equal(page.composeImages.length,0);
});
test('搜索：退出后旧请求不能写入历史，重新打开重置四类结果',async()=>{
  const {page,api}=fixture(),wait=Promise.withResolvers();
  Object.assign(page,{screen:'search',screenStack:['main','search'],keyword:'old',searchCategory:3});
  api.search=()=>wait.promise;
  const pending=page.doSearch();
  page.closeSearch();
  wait.resolve({posts:[{}],users:[{}],topics:[{}]});
  await pending;
  assert.equal(page.recentSearches.length,0);
  page.pushStack=layer=>{page.screen=layer};
  page.openSearch();
  assert.equal(page.searchCategory,0);
  assert.equal(page.searchingTopics,false);
  assert.equal(page.searchPosts.length+page.searchUsers.length+page.searchTopics.length,0);
});
test('搜索：补查圈子失败不影响动态和用户，再次查询可恢复',async()=>{
  const {page,api}=fixture();
  page.keyword='test';
  api.search=async()=>({posts:[{id:'p'}],users:[{id:'u'}],topics:[]});
  api.searchTopics=async()=>{throw Error('failed')};
  await page.doSearch();await tick();
  assert.equal(page.topicLookupFailed,true);
  assert.equal(page.searchPosts[0].id,'p');
  assert.equal(page.searchUsers[0].id,'u');
  api.searchTopics=async()=>[{id:'t'}];
  await page.doSearch();await tick();
  assert.equal(page.topicLookupFailed,false);
  assert.equal(page.searchTopics[0].id,'t');
  assert.equal(page.recentSearches.length,1);
});
test('草稿写入失败：保存后仍留在编辑页，图片和文字不丢失',async()=>{
  const {page,api,messages}=fixture();
  Object.assign(page,{screen:'compose',composeText:'draft',composeImages:['local']});
  api.choice=1;
  page.composePrefs.flush=async()=>{throw Error('full')};
  page.cancelCompose();await tick();
  assert.equal(page.screen,'compose');
  assert.equal(page.composeText,'draft');
  assert.equal(page.composeImages.length,1);
  assert.match(messages.at(-1),/保存失败/);
});
test('下拉刷新他人主页：资料失败保留列表，重试等待新动态',async()=>{
  const {page,api,finish,messages}=fixture(),wait=Promise.withResolvers();
  Object.assign(page,{screen:'user',userPosts:[{id:'old'}]});
  api.getProfile=async()=>{throw Error('offline')};
  await page.refreshCurrentUser();finish();
  assert.match(messages.at(-1),/刷新失败/);
  assert.equal(page.userPosts[0].id,'old');
  api.getProfile=async()=>({username:''});
  page.loadUserPosts=(name,reset)=>{assert.equal(name,'u');assert.equal(reset,true);return wait.promise};
  const pending=page.refreshCurrentUser();
  await tick();finish();assert.equal(page.userRefreshing,true);
  wait.resolve();await pending;finish();assert.equal(page.userRefreshing,false);
});

test('看图：横滑翻页、边界回弹、短距离下拉和下滑退出',()=>{
  const {page}=fixture();
  const viewer=method('ImageViewer');
  const start=viewer.indexOf('PanGesture(');
  const end=viewer.indexOf('LongPressGesture(',start);
  assert.ok(start>0 && end>start);
  const handlers={};
  const pan={};
  for (const name of ['onActionStart','onActionUpdate','onActionEnd','onActionCancel']) {
    pan[name]=fn=>{handlers[name]=fn;return pan};
  }
  const gesture=viewer.slice(start,end).trim().replace(/,$/,'');
  const bind=runInNewContext(stripTypeScriptTypes('(function(){return '+gesture+'})'),{PanGesture:()=>pan});
  bind.call(page);
  const results=[];
  Object.assign(page,{previewZoom:1,previewRatios:[],previewIndex:0,previewUrls:['a','b'],pageWidth:360,
    settlePreviewSwipe:index=>{results.push(index);page.previewIndex=index},
    springPreviewDrag:()=>results.push('spring'),closePreview:()=>results.push('close')});
  function drag(offsetX,offsetY){
    page.previewDragX=0;page.previewDragY=0;
    handlers.onActionStart();
    handlers.onActionUpdate({offsetX,offsetY});
    handlers.onActionEnd({velocityX:0,velocityY:0});
  }
  drag(-150,2);drag(-150,0);drag(170,0);drag(2,45);drag(0,145);
  assert.deepEqual(results,[1,'spring',0,'spring','close']);
});

test('发现：按发帖次数推荐，排除同一动态的重复记录，同频按成功发布记录排序',()=>{
  const {page}=fixture();
  page.recentTopics=[{id:'b',content:'手帐'},{id:'a',content:'远足'}];
  page.myPosts=[['1','a'],['2','b'],['3','c'],['4','c'],['1','a']].map(([id,topicId])=>({id,topicId,topicName:topicId}));
  page.discoverTopics=[{id:'a',content:'重复'},{id:'d',content:'广场'}];
  assert.equal(page.recommendedTopics().map(t=>t.id).join(''),'cbad');
  assert.equal(page.recentTopics[0].id,'b');
  assert.equal(page.discoverTopics.length,2);
});
test('发现：无发帖时使用推荐，首次发帖后立刻靠前，切换账号不保留旧话题',()=>{
  const {page}=fixture();
  page.myPosts=[];
  page.discoverTopics=Array.from({length:17},(_,i)=>({id:String(i),content:'话题'+i}));
  assert.equal(page.recommendedTopics().length,12);
  page.rememberRecentTopic('own','我发布的');
  assert.equal(page.recommendedTopics()[0].id,'own');
  page.recentTopics=[];
  assert.equal(page.recommendedTopics()[0].id,'0');
});
test('个人主页：相册末行均分余量，预览序号与原图对应',()=>{
  const {page}=fixture();
  page.myPosts=[{imageUrls:['a','b','','c','d'],thumbnailUrls:['x','y','z','w']}];
  const rows=page.albumRows();
  assert.equal(rows.length,2);
  assert.equal(rows[0].thumbs.join(''),'xy');
  assert.equal(rows[1].first,2);
  assert.equal(rows[1].images.join(''),'cd');
  assert.equal(rows[1].thumbs.join(''),'wd');
  for(let count=1;count<=35;count++){
    const urls=Array.from({length:count},(_,i)=>String(i+1));
    page.myPosts=[{imageUrls:urls,thumbnailUrls:[]}];
    let i=0;
    for(const row of page.albumRows()){
      assert.equal(row.first,i);
      assert.ok(row.images.length<=3 && (count===1||row.images.length>=2));
      for(const uri of row.images)assert.equal(uri,urls[i++]);
    }
    assert.equal(i,count);
  }
});
test('个人主页：首次切换沿用当前位置，返回分栏还原阅读位置，连续快滑丢弃旧帧',()=>{
  const {page}=fixture();
  let y=420,more=0;
  const frames=[],positions=[];
  Object.assign(page,{meSection:0,sectionEpoch:0,sectionPositions:[-1,-1,-1],sectionRows:[-1,-1,-1],sectionInsets:[0,0,0],bookmarkQuery:'abc',
    readOffset:()=>y,meScroller:{scrollTo({yOffset}){y=yOffset;positions.push(y)}},
    getUIContext:()=>({postFrameCallback:f=>frames.push(f)}),schedulePaging:()=>more++});
  page.selectMeSection(0);page.selectMeSection(-1);page.selectMeSection(1);
  frames.shift().run();assert.equal(y,420);
  y=723;page.selectMeSection(0);frames.shift().run();assert.equal(y,420);
  page.selectMeSection(2);page.selectMeSection(1);
  frames.splice(0).forEach(f=>f.run());
  assert.deepEqual(positions,[420,420,723]);
  assert.equal(more,3);assert.equal(page.bookmarkQuery,'abc');
  assert.equal(page.screen,'main');assert.equal(page.meSection,1);
});
test('个人主页：虚拟列表重新估算总高度后仍按行与行内位置恢复',()=>{
  const {page}=fixture(),frames=[],moves=[];
  Object.assign(page,{meSection:0,sectionEpoch:0,statusInset:40,sectionPositions:[-1,-1,-1],
    sectionRows:[-1,-1,-1],sectionInsets:[0,0,0],readOffset:()=>860,
    meScroller:{getItemIndex:()=>3,getItemRect:()=>({height:470,y:-56}),
      scrollTo:()=>{},scrollToIndex:(...args)=>moves.push(args)},
    getUIContext:()=>({postFrameCallback:f=>frames.push(f)}),schedulePaging:()=>{}});
  page.selectMeSection(1);frames.shift().run();
  page.selectMeSection(0);frames.shift().run();
  assert.deepEqual(JSON.parse(JSON.stringify(moves)),[[3,false,0,{extraOffset:96}]]);
});
test('收藏：点按写入，详情可读，取消后主页搜索结果同步清空',async()=>{
  const {page}=fixture();
  const post={id:'x',type:'ORIGINAL_POST',authorName:'小河',content:'武汉'};
  await page.toggleBookmark(post);
  assert.equal(page.isSaved('x'),true);page.bookmarkQuery='武汉';assert.equal(page.filteredBookmarks().length,1);
  await page.toggleBookmark({...post});
  assert.equal(page.isSaved('x'),false);assert.equal(page.filteredBookmarks().length,0);
});
test('玻璃：统一清透、光感和阴影，设备不支持时改用薄模糊',()=>{
  const {page}=fixture();
  for(const dark of [true,false]){
    Object.assign(page,{darkNow:()=>dark,hasGlass:true});
    const m=page.navigationMaterial();
    assert.equal(m.style,0);assert.ok(m.lightEffect.color);assert.ok(m.interactive && m.applyShadow);
    assert.equal(page.surfaceBlur(),0);page.hasGlass=false;assert.equal(page.surfaceBlur(),1);
  }
});
test('页面结构：四宫格入口已移除，选圈遮罩在根窗口层，内容避开系统手势区',()=>{
  assert.doesNotMatch(src,/sys\.symbol\.more|this\.PostActions\(|this\.PersonalMenu\(|this\.LibraryView\(/);
  assert.match(src,/sys\.symbol\.bookmark_fill/);
  const root=src.slice(src.indexOf('  build() {',src.indexOf('@Entry')));
  assert.match(root,/composeTopicPickerOpen/);assert.match(root,/bottom: 16 \+ this\.gestureInset/);
  assert.doesNotMatch(method('ComposeView'),/composeTopicPickerOpen/);
  assert.match(method('MeSections'),/TabContent.*动态[\s\S]*TabContent.*相册[\s\S]*TabContent.*收藏/);
});

test('状态：同为首张时切换作者、缺图占位、重复点击与空组',()=>{
  const {page}=fixture();
  let restarts=0;
  Object.assign(page,{storyOpen:true,storyViewerUserId:'a',storyViewerAvatar:'photoA',storyIndex:0,
    storySheetMode:'comments',storyComments:[{}],markActiveStoryRead(){restarts++},flyStoryAvatar(g){this.moved=g.userId}});
  const second={userId:'b',authorName:'乙',avatarUrl:'photoB',stories:[{id:'2'}]};
  page.switchStoryGroup(second);
  assert.equal(page.storyViewerAvatar,'photoB');
  assert.equal(page.storyViewerName,'乙');
  assert.equal(page.storyViewerStories[0].id,'2');
  assert.equal(page.moved,'b');
  assert.equal(page.storyComments.length,0);
  page.switchStoryGroup(second);
  page.switchStoryGroup({userId:'c',stories:[]});
  assert.equal(restarts,1);
  page.switchStoryGroup({userId:'a',stories:[{id:'1'}]});
  assert.equal(page.storyViewerAvatar,'');
  assert.equal(page.storyViewerName,'即友');
  assert.match(method('StoryViewer'),/JSON\.stringify\(\[this\.storyViewerUserId, this\.storyViewerName, url\]\)/);
});

test('收藏：缩略图优先，转发补图，去重限三张，重启后仍可见',async()=>{
  const {page,values}=fixture();
  const root='https://img.example.org/';
  await page.toggleBookmark({id:'p',type:'REPOST',authorName:'A',imageUrls:[root+'full',root+'2'],
    thumbnailUrls:[root+'small',''],targetThumbnailUrls:[root+'2',root+'3',root+'4']});
  page.bookmarks=[];
  values.get('bookmarks_v1').push(JSON.stringify(['old','ORIGINAL_POST','A','照片','','']));
  await page.initComposeState('one',1);
  assert.deepEqual(Array.from(page.bookmarks[0].savedPreviewUrls),['small','2','3'].map(n=>root+n));
  assert.equal(page.bookmarks[1].savedPreviewUrls,undefined);
  assert.equal(page.bookmarkPhotos({imageUrls:['file:///photo','javascript:test',root+'a'.repeat(1040)]}).length,0);
});
test('收藏：旧记录按需补图，不重复请求，不把已删除的记录加回来',async()=>{
  const {page,api}=fixture(),wait=Promise.withResolvers();
  const old={id:'p',type:'ORIGINAL_POST'};
  let count=0;
  page.findPostById=()=>null;
  page.bookmarks=[old];
  api.getPostDetail=()=>{count++;return wait.promise};
  const loading=page.fillSavedPhotos(old);
  await page.fillSavedPhotos(old);
  page.bookmarks=[];
  wait.resolve({id:'p',imageUrls:['https://example.com/a']});
  await loading;
  assert.equal(page.bookmarks.length,0);
  assert.equal(count,1);
  page.bookmarks=[old];
  await page.fillSavedPhotos(old);
  assert.equal(page.bookmarks[0].savedPreviewUrls[0],'https://example.com/a');
});
test('搜索：圆形入口与目标页共用转场，重复点按不叠层，动效可关',()=>{
  for(const enabled of [false,true]){
    const {page,animations}=fixture();
    Object.assign(page,{activeTab:1,animEnabled:enabled,pushStack(layer){this.screen=layer;this.screenStack.push(layer)}});
    page.openSearch();page.openSearch();
    assert.equal(page.screenStack.length,2);
    page.closeSearch();page.closeSearch();
    assert.equal(page.screen,'main');
    assert.equal(animations.length,enabled?2:0);
  }
  assert.equal(src.match(/geometryTransition\('discover_search'\)/g).length,2);
  assert.match(method('DiscoverSearchButton'),/ButtonType.Circle[\s\S]*magnifyingglass[\s\S]*systemMaterial/);
});
test('转发：卡片及引用区空白进入原动态，蓝色链接不占整行，评论仍打开转发',()=>{
  assert.match(method('PostCard'),/item\.targetId !== item\.id[\s\S]*this\.openOriginal\(item\)/);
  assert.match(method('CompactText'),/constraintSize\(\{ maxWidth: '100%' \}\)[\s\S]*openSharedLink/);
  assert.match(method('InteractionBar'),/this\.openDetail\(item, scope, true\)/);
});

test('收藏：作者头像和三张图可恢复，兼容旧版图片预览，过滤非法头像地址',async()=>{
  const {page,values}=fixture();
  const photo='https://img.example.org/photo.jpg', avatar='https://img.example.org/author.jpg';
  await page.toggleBookmark({id:'p',type:'ORIGINAL_POST',authorName:'A',avatarUrl:avatar,imageUrls:[photo]});
  values.get('bookmarks_v1').push(JSON.stringify(['old','ORIGINAL_POST','B','旧收藏','','','v2',photo]),
    JSON.stringify(['bad','REPOST','C','转发','','','v3','file:///bad',photo]));
  page.bookmarks=[];
  await page.initComposeState('one',1);
  assert.equal(page.bookmarks[0].avatarUrl,avatar);
  assert.equal(page.bookmarks[0].savedPreviewUrls[0],photo);
  assert.equal(page.bookmarks[1].savedPreviewUrls[0],photo);
  assert.ok(!page.bookmarks[2].avatarUrl);
  page.findPostById=()=>({id:'old',avatarUrl:avatar,imageUrls:[]});
  await page.fillSavedPhotos(page.bookmarks[1]);
  assert.equal(page.bookmarks[1].avatarUrl,avatar);
  assert.equal(page.bookmarks[1].savedPreviewUrls[0],photo);
});

test('状态评论：最新和最赞从不同的首屏开始，分页跟随当前顺序',async()=>{
  const {page,api}=fixture(),requests=[];
  Object.assign(page,{storyOrder:'LIKES',storyOpen:true,storySheetMode:'comments',activeStory:()=>({id:'s'})});
  api.getStoryComments=async(id,key,order)=>{
    requests.push([key,order]);
    return {comments:[{id:key||order}],loadMoreKey:key?null:order+'-more'};
  };
  await page.loadActiveStoryComments();
  await page.loadActiveStoryComments(false,'TIME');
  await page.loadActiveStoryComments(true);
  assert.deepEqual(requests,[[null,'LIKES'],[null,'TIME'],['TIME-more','TIME']]);
  assert.equal(page.storyComments.map(c=>c.id).join(','),'TIME,TIME-more');
});

test('看图：按窗口密度与安全区计算当前缩略图，离屏或已回收时仅淡出',()=>{
  const {page}=fixture();
  const rect={size:{width:240,height:180},windowOffset:{x:48,y:260}};
  Object.assign(page,{pageWidth:360,pageHeight:800,statusInset:30,gestureInset:10,pageOriginX:4,pageOriginY:10,
    getUIContext:()=>({px2vp:x=>x/2,getComponentUtils:()=>({getRectangleById:key=>{
      if (key!=='p_album_mine_1') throw Error('recycled');
      return rect;
    }})})});
  const measure=()=>Array.from(page.targetTransform('p_album_mine_1'));
  assert.deepEqual(measure(),[1/3,-100,-245]);
  rect.windowOffset.y=760;
  assert.deepEqual(measure(),[1/3,-100,5]);
  rect.windowOffset.y=-100;
  assert.deepEqual(measure(),[0.94,0,0]);
  assert.deepEqual(Array.from(page.targetTransform('missing')),[0.94,0,0]);
});

test('看图：横滑未结束时返回，以新图为目标，重复返回和旧回调均无效',()=>{
  const {page,animations,finish}=fixture();
  const targets=[];
  Object.assign(page,{previewOpen:true,previewClosing:false,previewRatios:[],previewIndex:0,previewUrls:['a','b'],
    previewGroup:'album_mine',previewKey:'p_album_mine_0',animEnabled:true,scrollPreviewStrip(){},
    targetTransform:key=>{targets.push(key);return [0.33,105,70]}});
  page.settlePreviewSwipe(1,360);
  page.closePreview();page.closePreview();
  assert.deepEqual(targets,['p_album_mine_1']);
  assert.deepEqual([page.heroX,page.heroY,page.heroAlpha,page.backdropAlpha],[105,70,0,0]);
  animations[0]();animations[2]();
  assert.equal(page.previewOpen,false);
  page.previewOpen=true;page.previewSequence++;page.revealPreview();
  finish();
  assert.equal(page.previewOpen,true);
  assert.equal(page.heroAlpha,1);
  page.animEnabled=false;
  page.closePreview();
  assert.equal(page.previewOpen,false);
  assert.equal(page.heroAlpha,0);
  assert.equal(animations.length,3);
});

test('发现：移除右上刷新，保留下拉与空内容重试',()=>{
  const discover=src.slice(src.indexOf('  DiscoverHeader() {'),src.indexOf('this.refreshDiscover();',src.indexOf('  DiscoverHeader() {'))+23);
  assert.doesNotMatch(discover,/换一批|LineIcon\('refresh'/);
  assert.match(discover,/Button\('重新加载'\)/);
  assert.match(discover,/Refresh\(\{ refreshing: this.discoverRefreshing/);
  assert.match(discover,/this.refreshDiscover\(\)/);
});

test('单图隐藏缩略条，长图按宽度阅读且上下边界不会拖出空白',()=>{
  const {page}=fixture();
  Object.assign(page,{previewOpen:true,previewClosing:false,pageWidth:360,pageHeight:800,statusInset:30,gestureInset:10,
    previewZoom:1,previewIndex:0,previewUrls:['x'],previewRatios:[]});
  page.recordPhotoSize(0,'stale',300,6000);
  assert.equal(page.longPhotoHeight(0),0);
  page.recordPhotoSize(0,'x',600,4800);
  assert.equal(page.longPhotoHeight(0),2950);
  page.applyPreviewPan(0,-9999);assert.equal(page.previewPanY,-2190);
  page.applyPreviewPan(0,90);assert.equal(page.previewPanY,0);
  assert.match(method('ImageViewer'),/previewUrls.length > 1\) \{\s*List\(\{ scroller: this.previewStripScroller/);
});
test('主页与通知：支持横滑，仅显示点赞',()=>{
  assert.match(method('MeView'),/priorityGesture\(PanGesture\(\{ direction: PanDirection.Horizontal/);
  assert.match(method('MeView'),/this.selectMeSection/);
  assert.doesNotMatch(src,/赞和收藏|我的动态|玻璃强度/);
  assert.match(method('NoticeView'),/NoticeTabItem\('点赞', 'like'\)/);
});

test('长按照片仅明确选择保存后调用系统相册，重复长按及跨账号确认无效',async()=>{
  const {page}=fixture();
  const saves=[];
  let confirm;
  Object.assign(page,{sessionEpoch:1,tc:x=>x,accentInk:()=>'',savePreviewImage:url=>saves.push(url),
    getUIContext:()=>({getPromptAction:()=>({showDialog:()=>new Promise(resolve=>{confirm=resolve})})})});
  const first=page.confirmPhotoSave('a');await page.confirmPhotoSave('b');
  confirm({index:0});await first;assert.equal(saves.length,0);
  const second=page.confirmPhotoSave('c');confirm({index:1});await second;
  const third=page.confirmPhotoSave('d');page.sessionEpoch++;confirm({index:1});await third;
  assert.deepEqual(saves,['c']);
});
test('账号资料：只提交昵称和简介，回读核对成功后更新，展示项保持本机隔离',async()=>{
  const {page,api}=fixture();
  const saved=new Map(),writes=[];
  const profile={id:'one',screenName:'甲',bio:'签名'};
  api.getProfile=async()=>({...profile});
  api.editProfile=async(name,bio)=>{writes.push([name,bio]);profile.screenName=name;profile.bio=bio};
  Object.assign(page,{profileBeforeEdit:['甲','签名','',''],profileDraft:[' 乙 ','','武汉','摄影'],profileEditor:true,hiddenProfile:[],
    composePrefs:{put:(k,v)=>saved.set(k,v),flush:async()=>{}}});
  await page.saveAccountProfile();
  assert.equal(page.profileEditor,false);
  assert.deepEqual(writes,[['乙','']]);
  assert.equal(page.profile.screenName,'乙');
  assert.deepEqual([...saved.get('profile_local_v1')],['','','武汉','摄影']);
  await page.changeProfileField('所在地',false);
  assert.deepEqual([...saved.get('profile_hidden_v1')],['所在地']);
  page.composePrefs.flush=async()=>{throw Error('disk')};
  await page.changeProfileField('所在地',true);
  assert.deepEqual([...page.hiddenProfile],['所在地']);
});

test('提及卡片：正文与评论共用头像、昵称、主题底色和点击跳转',()=>{
  const chip=method('MentionChip');
  assert.match(chip,/ContainerSpan\(\)/);
  assert.match(chip,/ImageSpan\(piece.avatar/);
  assert.match(chip,/textBackgroundStyle/);
  assert.ok(chip.split('this.visitMention(piece)').length >= 4);
  for(const view of ['CommentText','CompactText'])assert.match(method(view),/this\.MentionChip\(piece\)/);
});

test('状态点赞：快速翻页后按动态去重，后发请求先成功，前一条单独回滚',async()=>{
  const {page,api}=fixture();
  const first=Promise.withResolvers(),second=Promise.withResolvers(),calls=[];
  Object.assign(page,{
    storyViewerStories:['a','b'].map(id=>({id,liked:false,likeCount:8})),storyIndex:0,
    activeStory(){return this.storyViewerStories[this.storyIndex]},
    applyStoryUpdate(story){
      this.storyViewerStories[this.storyViewerStories.findIndex(x=>x.id===story.id)]=story;
    },
    markActiveStoryRead(){}
  });
  api.likeStory=id=>{calls.push(id);return id==='a'?first.promise:second.promise};
  const a=page.toggleStoryLike();
  assert.equal(page.activeStory().liked,true);
  page.changeStory(1);
  assert.equal(page.storyLikeBusy,false);
  const b=page.toggleStoryLike();
  page.changeStory(0);
  await page.toggleStoryLike();
  assert.deepEqual(calls,['a','b']);
  second.resolve();await b;
  assert.equal(page.storyLikeBusy,true);
  first.reject(Error('offline'));await a;
  assert.equal(page.activeStory().liked,false);
  assert.equal(page.activeStory().likeCount,8);
  page.changeStory(1);
  assert.equal(page.storyLikeBusy,false);
  assert.equal(page.activeStory().liked,true);
  assert.equal(page.activeStory().likeCount,9);
  assert.equal(page.pendingStoryLikes.size,0);
});

test('账号保存：服务端拒绝、回读不同、其他设备改名、账号切换均不显示成功',async()=>{
  for (const mode of ['fail','different','conflict','stale']){
    const {page,api,messages}=fixture();
    let writes=0;
    Object.assign(page,{profileBeforeEdit:['甲','签名','',''],profileDraft:['乙','签名','',''],profileEditor:true});
    api.getProfile=async()=>({id:'one',screenName:mode==='conflict'?'丙':'甲',bio:'签名'});
    api.editProfile=async(name,bio)=>{
      writes++;assert.equal(name,'乙');assert.equal(bio,undefined);
      if(mode==='fail')throw Error('拒绝');
      if(mode==='stale')page.sessionEpoch++;
    };
    await page.saveAccountProfile();
    assert.equal(page.profileEditor,true);
    assert.equal(page.profileDraft[0],'乙');
    assert.equal(writes,mode==='conflict'?0:1);
    assert.ok(!messages.includes('账号资料已更新'));
  }
});
test('提及：账号绑定直达，纯文本重名显示候选，取消时不误跳',async()=>{
  const {page,api}=fixture();
  const calls=[];
  Object.assign(page,{detail:{id:'p'},mentionFaces:new Map(),mentionSeq:0,openUser:id=>calls.push(id)});
  api.searchMentionUsers=async()=>[{username:'a',screenName:'同名'},{username:'b',screenName:'同名'}];
  page.getUIContext=()=>({getPromptAction:()=>({showActionMenu:async()=>({index:1})})});
  await page.visitMention({value:'@同名',username:'bound'});
  await page.visitMention({value:'@同名',username:''});
  page.getUIContext=()=>({getPromptAction:()=>({showActionMenu:async()=>{throw Error('cancel')}})});
  await page.visitMention({value:'@同名',username:''});
  assert.deepEqual(calls,['bound','b']);
});
test('头像转场：从点击区域中心移动到实测坐标，快速返回取消旧帧',()=>{
  const {page}=fixture();
  let frame,finish;
  const ui={postFrameCallback:f=>frame=f,px2vp:n=>n/2,
    getComponentUtils:()=>({getRectangleById:()=>({windowOffset:{x:60,y:254},size:{width:112}})}),
    animateTo:(args,cb)=>{finish=args.onFinish;cb()}};
  Object.assign(page,{screen:'user',pageOriginX:2,pageOriginY:4,avatarSequence:0,areaNumber:Number,getUIContext:()=>ui});
  const area={width:36,globalPosition:{x:88,y:560}};
  page.startAvatarMove(area,'a','甲');
  assert.deepEqual([page.avatarX,page.avatarY],[76,546]);
  frame.run();assert.deepEqual([page.avatarX,page.avatarY,page.avatarScale],[28,123,1]);
  finish();assert.equal(page.avatarMoving,false);
  page.startAvatarMove(area,'b','乙');page.cancelAvatarMove();frame.run();
  assert.equal(page.avatarMoving,false);
});
test('头像转场等到目标行完成布局，始终取不到尺寸时恢复显示',()=>{
  const {page}=fixture(),frames=[];
  let width=0,started=0;
  const ui={postFrameCallback:f=>frames.push(f),px2vp:n=>n,
    getComponentUtils:()=>({getRectangleById:()=>({windowOffset:{x:16,y:123},size:{width}})}),
    animateTo:(args,cb)=>{started++;cb();args.onFinish()}};
  Object.assign(page,{screen:'user',pageOriginX:0,pageOriginY:0,avatarSequence:0,areaNumber:Number,getUIContext:()=>ui});
  const area={width:36,globalPosition:{x:24,y:560}};
  page.startAvatarMove(area,'a','甲');
  frames.shift().run();assert.equal(started,0);assert.equal(page.avatarMoving,true);
  width=56;frames.shift().run();assert.equal(started,1);assert.equal(page.avatarMoving,false);
  width=0;page.startAvatarMove(area,'b','乙');
  for(let i=0;i<5;i++)frames.shift().run();
  assert.equal(started,1);assert.equal(page.avatarMoving,false);assert.equal(frames.length,0);
});
test('主页移除常发圈子，话题在正文后，动态与评论均使用两端对齐',()=>{
  assert.doesNotMatch(method('MeView'),/常发圈子/);
  assert.doesNotMatch(method('ProfilePreferences'),/常发圈子/);
  for(const name of ['CommentText','CompactText'])assert.match(method(name),/TextAlign.JUSTIFY/);
  for(const name of ['PostCard','DetailView']){
    const view=method(name);
    assert.ok(view.indexOf('this.PostTopic(')>view.indexOf('this.CompactText('));
  }
});
