import { AccentPicker, BranchBirds, paletteFor } from './Brand';
import { abilityAccessCtrl, bundleManager, common, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { resourceManager } from '@kit.LocalizationKit';
import { LengthMetrics, FrameCallback, promptAction, curves, KeyboardAvoidMode, uiMaterial, window } from '@kit.ArkUI';
import { deviceInfo, pasteboard } from '@kit.BasicServicesKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { connection, http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { webview } from '@kit.ArkWeb';
import { WebPreview } from './WebPreview';
import { CompactBody, WebLink, TextPiece, MentionRef, commentPieces, mentionText, mediaSite, addressHost, compactBody, isWebAddress, PROJECT_ADDRESS } from '../util/WebLinks';
import { JikeApi } from '../service/JikeApi';
import { toPostUi } from '../model/Normalize';
import { CommentUi, FeedPage, NoticeUi, PostUi, StoryGroupUi, StoryUi, TopicUi, UserUi, VisitorRecordUi } from '../model/Models';

@Component
struct SharedPreview {
  link: WebLink = { address: '', label: '' };
  @Prop ink: string = '#1261C6';
  @Prop muted: string = '#666666';
  @Prop tileColor: string = '#F4F5F6';
  @State title: string = '';
  @State cover: string = '';
  private static cache: Map<string, WebLink> = new Map();

  async aboutToAppear(): Promise<void> {
    this.title = this.link.label;
    this.cover = this.link.cover || '';
    const url = this.link.address;
    if (!mediaSite(url) || (this.cover && this.title !== addressHost(url))) { return; }
    try {
      const card = SharedPreview.cache.get(url) ?? await JikeApi.get().mediaPreview(url);
      if (card && url === this.link.address) {
        if (SharedPreview.cache.size >= 64) { SharedPreview.cache.clear(); }
        SharedPreview.cache.set(url, card);
        if (this.title === addressHost(url) && card.label) { this.title = card.label; }
        if (!this.cover && card.cover) { this.cover = card.cover; }
      }
    } catch (_) {}
  }

  build() {
    Row({ space: 11 }) {
      if (this.cover) {
        Image(this.cover).width(62).height(62).borderRadius(9).objectFit(ImageFit.Cover)
          .onError(() => { this.cover = ''; })
      }
      Column({ space: 5 }) {
        Text(this.title || this.link.label).fontSize(15).lineHeight(21).fontWeight(FontWeight.Medium)
          .fontColor(this.ink).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.title !== addressHost(this.link.address) || mediaSite(this.link.address)) {
          Text(mediaSite(this.link.address) || this.link.source || addressHost(this.link.address))
            .fontSize(12).fontColor(this.muted).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(13).fontColor([this.muted])
    }.width('100%').padding(10).borderRadius(12).backgroundColor(this.tileColor)
  }
}

@Component
struct AlbumImage {
  url: string = '';
  thumb: string = '';
  @State failed: boolean = false;
  @State useOriginal: boolean = false;

  build() {
    Stack() {
      if (this.failed) {
        Text('加载失败').fontSize(12).fontColor('#888888')
      } else {
        Image(this.useOriginal || !this.thumb ? this.url : this.thumb)
          .width('100%').height('100%').objectFit(ImageFit.Cover).draggable(false)
          .onError(() => {
            if (!this.useOriginal && this.thumb !== this.url) { this.useOriginal = true; }
            else { this.failed = true; }
          })
      }
    }.width('100%').height('100%')
  }
}

interface AlbumRow {
  first: number;
  images: string[];
  thumbs: string[];
}

class NextFrame extends FrameCallback {
  private task: () => void;
  constructor(task: () => void) {
    super();
    this.task = task;
  }
  onFrame(_time: number): void { this.task(); }
}
function emptyUserUi(): UserUi {
  return {
    id: '',
    username: '',
    screenName: '',
    bio: '',
    followingCount: 0,
    followerCount: 0,
    postCount: -1,
    verified: false,
    following: false,
    avatarUrl: '',
    visitInfo: null
  };
}

function emptyStoryUi(): StoryUi {
  return {
    id: '',
    userId: '',
    username: '',
    authorName: '',
    avatarUrl: '',
    imageUrl: '',
    thumbUrl: '',
    createdAt: '',
    timeText: '',
    liked: false,
    likeCount: 0,
    commentCount: 0,
    viewerCount: 0,
    text: ''
  };
}

function emptyPostUi(): PostUi {
  return {
    id: '',
    type: 'ORIGINAL_POST',
    content: '',
    createdAt: '',
    timeText: '',
    authorName: '',
    authorUsername: '',
    avatarUrl: '',
    topicId: '',
    topicName: '',
    likeCount: 0,
    commentCount: 0,
    repostCount: 0,
    liked: false,
    pinned: false,
    imageUrls: [],
    imageAspects: [],
    linkTitle: '',
    linkUrl: '',
    targetAuthorName: '',
    targetContent: '',
    targetImageUrls: []
  };
}

function copyPost(p: PostUi): PostUi {
  return {
    id: p.id,
    type: p.type,
    content: p.content,
    mentions: p.mentions,
    targetMentions: p.targetMentions,
    targetTopicName: p.targetTopicName, targetTopicId: p.targetTopicId,
    createdAt: p.createdAt,
    timeText: p.timeText,
    authorName: p.authorName,
    authorUsername: p.authorUsername,
    avatarUrl: p.avatarUrl,
    topicId: p.topicId,
    topicName: p.topicName,
    likeCount: p.likeCount,
    commentCount: p.commentCount,
    repostCount: p.repostCount,
    liked: p.liked,
    pinned: p.pinned,
    imageUrls: p.imageUrls,
    thumbnailUrls: p.thumbnailUrls,
    imageAspects: p.imageAspects,
    linkTitle: p.linkTitle,
    linkImage: p.linkImage,
    linkSource: p.linkSource,
    linkDescription: p.linkDescription,
    videoUrl: p.videoUrl,
    linkUrl: p.linkUrl,
    targetAuthorName: p.targetAuthorName,
    targetAuthorUsername: p.targetAuthorUsername,
    targetAvatarUrl: p.targetAvatarUrl,
    targetLikeCount: p.targetLikeCount,
    targetCommentCount: p.targetCommentCount,
    targetRepostCount: p.targetRepostCount,
    targetLinkSource: p.targetLinkSource,
    targetLinkImage: p.targetLinkImage,
    videoSources: p.videoSources,
    targetLinkUrl: p.targetLinkUrl,
    targetLinkTitle: p.targetLinkTitle,
    targetContent: p.targetContent,
    hasVideo: p.hasVideo,
    videoCover: p.videoCover,
    targetId: p.targetId,
    targetThumbnailUrls: p.targetThumbnailUrls,
    savedPreviewUrls: p.savedPreviewUrls,
    targetImageUrls: p.targetImageUrls
  };
}

function copyUserUi(u: UserUi): UserUi {
  return {
    id: u.id,
    username: u.username,
    screenName: u.screenName,
    location: u.location, joined: u.joined, verifiedText: u.verifiedText,
    bio: u.bio,
    followingCount: u.followingCount,
    followerCount: u.followerCount,
    postCount: u.postCount,
    verified: u.verified,
    following: u.following,
    avatarUrl: u.avatarUrl,
    visitInfo: u.visitInfo
  };
}

interface ProfileBatch {
  items: PostUi[];
  next: Object | null;
  stalled: boolean;
}
// 关注、发现与个人动态共用懒加载数据源，只创建可见区域及相邻卡片。
class PostDataSource implements IDataSource {
  private items: PostUi[] = [];
  private listeners: DataChangeListener[] = [];
  private revisions: Map<string, number> = new Map();
  private version: number = 0;

  key(id: string): string {
    return id + '_' + (this.revisions.get(id) ?? 0);
  }

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): PostUi {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const i: number = this.listeners.indexOf(listener);
    if (i >= 0) {
      this.listeners.splice(i, 1);
    }
  }

  changeItem(index: number, post: PostUi): void {
    this.items[index] = post;
    this.revisions.set(post.id, ++this.version);
    for (const listener of this.listeners) { listener.onDataChange(index); }
  }

  contains(id: string): boolean {
    return this.revisions.has(id);
  }

  append(items: PostUi[], batch: PostUi[]): void {
    for (const item of batch) { this.revisions.set(item.id, ++this.version); }
    this.items = items;
    // 一批仅通知一次，旧项的 key 保持不变。
    if (batch.length) {
      for (const l of this.listeners) { l.onDataReloaded(); }
    }
  }
  setItems(items: PostUi[]): void {
    // 仅替换内容有变化的卡片。分页保留对象引用，不序列化旧页。
    const previous: Map<string, PostUi> = new Map();
    for (const p of this.items) { previous.set(p.id, p); }
    const revisions: Map<string, number> = new Map();
    for (const p of items) {
      const old = previous.get(p.id);
      const same = old && (old === p || JSON.stringify(old) === JSON.stringify(p));
      revisions.set(p.id, same ? (this.revisions.get(p.id) ?? 0) : ++this.version);
    }
    this.revisions = revisions;
    this.items = items;
    for (const l of this.listeners) {
      l.onDataReloaded();
    }
  }
}
@Entry
@Component
struct Index {
  // 启动 / 登录
  @State @Watch('routeChanged') screen: string = 'boot';

  // 图片放大预览
  @State previewOpen: boolean = false;
  @State previewSrc: ResourceStr = '';
  @State previewKey: string = '';
  @State previewUrls: string[] = [];
  @State previewThumbs: string[] = [];
  @State previewIndex: number = 0;
  @State previewGroup: string = '';
  @State backdropAlpha: number = 0;
  // 整层从缩略图位置放大/缩回：heroScale + 位移；当前图片自身的缩放和平移单独记录，避免退出时先“复原”再收缩
  @State heroScale: number = 1;
  @State heroAlpha: number = 0;
  @State previewPullX: number = 0;
  @State heroX: number = 0;
  @State heroY: number = 0;
  @State previewZoom: number = 1;
  @State previewRatios: number[] = [];
  @State previewPanX: number = 0;
  @State previewPanY: number = 0;
  @State previewDragX: number = 0;
  @State previewDragY: number = 0;
  private previewClosing: boolean = false;
  private pageWidth: number = 360;
  private pageHeight: number = 800;
  private pageOriginX: number = 0;
  @State statusInset: number = 0;
  @State gestureInset: number = 0;
  private chromeWindow: window.Window | null = null;
  private chromeEpoch: number = 0;
  private onAvoidArea = (change: window.AvoidAreaOptions): void => {
    if (change.type === window.AvoidAreaType.TYPE_SYSTEM || change.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR ||
      change.type === window.AvoidAreaType.TYPE_CUTOUT) { this.readInsets(); }
  };
  private pageOriginY: number = 0;
  private pendingPreviewIndex: number = -1;
  private previewZoomStart: number = 1;
  private previewPanStartX: number = 0;
  private previewPanStartY: number = 0;
  private previewDragStartX: number = 0;
  private previewGestureMode: string = '';
  private previewStripScroller: Scroller = new Scroller();
  @State qrPayload: string = '';
  @State loginStatus: string = '';
  @State loginError: string = '';
  @State loginBusy: boolean = false;
  @State loginMode: string = 'qr'; // qr 扫码登录 / phone 手机号验证码登录
  @State phoneNumber: string = '';
  @State smsCode: string = '';
  @State smsSending: boolean = false;
  @State smsCountdown: number = 0;
  @State smsLoginBusy: boolean = false;
  @State smsError: string = '';
  @State smsStatus: string = '';
  private smsTimer: number = -1;
  private loginTimer: number = -1;
  private qrEpoch: number = 0;
  private smsDeadline: number = 0;
  private pageActive: boolean = true;

  // 沉浸光感/系统材质（API 26 起且设备支持时生效；否则回退为白底/深色底模糊玻璃）
  @State hasGlass: boolean = false;
  private readonly supportsFloatingMaterial: boolean =
    deviceInfo.sdkApiVersion >= 26 && uiMaterial.isImmersiveMaterialSupported();
  private glassPanel: uiMaterial.ImmersiveMaterial | undefined = undefined;
  private glassBar: uiMaterial.ImmersiveMaterial | undefined = undefined;
  // 首页动态列表滚动控制器：单击底栏「关注」时回到顶部并刷新
  private feedScroller: Scroller = new Scroller();
  // 列表卡片高度缓存 & 详情打开时源卡片占位高度（源卡片离场时保持列表不跳动）
  private postCardHeights: Map<string, number> = new Map();
  private detailSourceHeight: number = 0;
  private detailSourceScope: string = 'feed';
  private detailScroller: Scroller = new Scroller();
  // 同类型页面共用渲染器，重复入栈时按层保存被替换的页面状态。
  private resumes: Array<() => void> = [];
  @State detailKey: number = 0;
  @State topicKey: number = 0;
  @State userKey: number = 0;
  @State userListKey: number = 0;
  private sessionEpoch: number = 0;
  private profileSeq: number = 0;
  private accountKey: string = '';
  @State seenDiscover: boolean = false;
  @State seenNotices: boolean = false;
  @State seenMe: boolean = false;
  @State feedRefreshing: boolean = false;
  @State discoverRefreshing: boolean = false;
  @State noticesRefreshing: boolean = false;
  @State meRefreshing: boolean = false;
  @State userRefreshing: boolean = false;
  @State commentImage: string = '';
  @State detailUnavailable: boolean = false;
  private commentsSeq: number = 0;
  private commentAnchor: number = 0;
  private jumpRequested: boolean = false;
  private previewExitTimer: number = -1;
  @State browserAddress: string = '';
  private browserController: webview.WebviewController | null = null;
  @State videoOpen: boolean = false;
  @State videoSource: string = '';
  @State videoCover: string = '';
  @State videoError: string = '';
  @State videoReady: boolean = false;
  private videoRequest: number = 0;
  private videoPostId: string = '';
  private videoQueue: string[] = [];
  private videoTried: Set<string> = new Set();
  private videoRefreshed: boolean = false;
  private videoTimer: number = -1;
  private previewSequence: number = 0;
  private preferencesReady: Promise<void> | null = null;
  @State recentSearches: string[] = [];
  @State bookmarkQuery: string = '';
  @State bookmarks: PostUi[] = [];
  @State meSection: number = 0;
  @State sectionOffset: number = 0;
  @State sectionOpacity: number = 1;
  private sectionEpoch: number = 0;
  private sectionPositions: number[] = [-1, -1, -1];
  private sectionRows: number[] = [-1, -1, -1];
  private sectionInsets: number[] = [0, 0, 0];
  private profileBeforeEdit: string[] = [];
  @State profileFields: string[] = [];
  @State hiddenProfile: string[] = [];
  @State profileEditor: boolean = false;
  @State profileOptions: boolean = false;
  @State profileDraft: string[] = [];
  @State profileSaving: boolean = false;
  private bookmarkWriting: boolean = false;
  private fetchingSaved: Set<string> = new Set();
  @State searchCategory: number = 0;
  private resultScroller: Scroller = new Scroller();

  // 页面栈：main 为底，topic / search / user / userList / detail 依次叠加，返回时逐层弹出
  @State screenStack: string[] = ['main'];
  // 关注页顶部悬浮栏自动收起
  @State headerCollapsed: boolean = false;
  private lastFeedOffset: number = 0;
  private feedTravel: number = 0;

  // 设置项：使用独立 preferences 文件持久化，启动时显式读取，保证重启后仍然生效
  @State themeMode: string = 'system'; // system / light / dark
  @State accentStyle: string = 'forest';
  @State showStories: boolean = true;
  @State autoHideBar: boolean = false;
  @State offline: boolean = false;
  private network: connection.NetConnection | null = null;
  private networkTimer: number = -1;
  private pendingReconnect: boolean = false;
  private barTimer: number = -1;
  private barMoving: boolean = false;
  @State barHidden: boolean = false;
  @State animEnabled: boolean = true;   // 页面切换动画
  @State systemDark: boolean = false;
  private settingsPrefs: preferences.Preferences | null = null;

  // 主界面
  @State activeTab: number = 0;
  @State tabPulses: number[] = [0, 0, 0, 0];
  @State tabOrbit: number = 0;

  // 关注动态
  @State feed: PostUi[] = [];
  private discoverSource: PostDataSource = new PostDataSource();
  private feedSource: PostDataSource = new PostDataSource();
  private feedRefreshBusy: boolean = false;
  private refreshDelay: number = -1;
  @State feedMoreFailed: boolean = false;
  @State feedLoading: boolean = false;
  @State feedError: string = '';
  @State feedHasMore: boolean = true;
  private feedCursor: Object | null = null;

  // 关注人的状态（Story）：悬浮头部右侧圆形头像，点击展开全屏查看
  @State storyGroups: StoryGroupUi[] = [];
  @State storiesLoading: boolean = false;
  @State storiesLoaded: boolean = false;
  private storiesSeq: number = 0;
  @State storyOpen: boolean = false;
  @State storyViewerUserId: string = '';
  @State storyViewerName: string = '';
  @State storyViewerAvatar: string = '';
  @State storyViewerStories: StoryUi[] = [];
  @State storyIndex: number = 0;
  @State storyAvatarX: number = 0;
  @State storyAvatarY: number = 0;
  private storyFlight: number = 0;
  @State storySheetMode: string = '';
  private storyCommentsSeq: number = 0;
  private storyCommentCursor: Object | null = null;
  private storyCommentCursors: Set<string> = new Set();
  @State storyCommentsHasMore: boolean = false;
  @State storyComments: CommentUi[] = [];
  @State storyCommentsLoading: boolean = false;
  @State storyOrder: string = 'LIKES';
  @State storyCommentsError: string = '';
  @State storyLikeBusy: boolean = false;
  private pendingStoryLikes: Set<string> = new Set<string>();
  @State storyComposeOpen: boolean = false;
  @State storyComposeUri: string = '';
  @State storyComposeText: string = '';
  @State storyPublishing: boolean = false;

  // 搜索
  @State keyword: string = '';
  @State searchPressed: boolean = false;
  @State searchPosts: PostUi[] = [];
  @State searchUsers: UserUi[] = [];
  @State searchTopics: TopicUi[] = [];
  @State searching: boolean = false;
  @State searchingTopics: boolean = false;
  @State topicLookupFailed: boolean = false;
  @State searchDone: boolean = false;
  @State searchError: string = '';

  // 发现（动态广场：随机板块 / 随机内容）
  @State discoverPosts: PostUi[] = [];
  @State discoverTopics: TopicUi[] = [];
  @State discoverLoading: boolean = false;
  @State discoverLoadingMore: boolean = false;
  @State discoverError: string = '';
  @State discoverHasMore: boolean = true;
  @State discoverLoaded: boolean = false;
  private discoverCursor: Object | null = null;
  private discoverSeq: number = 0;
  private discoverCursors: Set<string> = new Set();
  private noticeCursors: Set<string> = new Set();
  private topicCursors: Set<string> = new Set();
  private userListCursors: Set<string> = new Set();

  // 仅在一页成功后推进游标。保留失败页供手动重试，同时拦住 A → B → A 循环。
  private hasNextPage(keys: Set<string>, reset: boolean, next: Object | null, count: number): boolean {
    if (reset) { keys.clear(); }
    if (next === null || !count) { return false; }
    const key = JSON.stringify(next);
    if (keys.has(key)) { return false; }
    keys.add(key);
    return true;
  }

  private discoverScroller: Scroller = new Scroller();

  // 通知
  @State notices: NoticeUi[] = [];
  @State noticesLoading: boolean = false;
  @State noticesError: string = '';
  @State noticesHasMore: boolean = false;
  @State unreadCount: number = 0;
  @State noticeCategory: string = 'all';
  private noticeCursor: Object | null = null;
  private noticeScroller: Scroller = new Scroller();

  // 我的
  @State profile: UserUi = emptyUserUi();
  @State profileError: boolean = false;
  @State profileLoaded: boolean = false;
  @State myPosts: PostUi[] = [];
  @State myPostsLoading: boolean = false;
  @State myPostsLoaded: boolean = false;
  @State myPostsHasMore: boolean = false;
  @State myPostsLoadingMore: boolean = false;
  @State profilePostTotal: number = -1;
  private pagingTimer: number = -1;
  private mineKeys: Set<string> = new Set();
  private userKeys: Set<string> = new Set();
  private meScroller: Scroller = new Scroller();
  private myPostsCursor: Object | null = null;
  private myPostsSeq: number = 0;
  @State myPostsFailed: boolean = false;
  private myPostsSource: PostDataSource = new PostDataSource();

  // 主页访客（接口仅返回今日访客数与最近一位访客，本机按时间记录最近看到过的访客）
  @State visitorHistory: VisitorRecordUi[] = [];
  @State visitorLoading: boolean = false;
  @State visitorError: string = '';
  @State visitorLoaded: boolean = false;
  private visitorHistoryLoaded: boolean = false;
  private visitorReqSeq: number = 0;

  // 动态详情
  @State detail: PostUi = emptyPostUi();
  @State detailExists: boolean = false;
  @State detailComments: CommentUi[] = [];
  @State detailHasMoreComments: boolean = false;
  @State detailOrder: string = 'LIKES';
  @State sortingComments: boolean = false;
  @State detailLoading: boolean = false;
  @State detailCommentsError: boolean = false;
  @State replyTargetId: string = '';
  @State replyTargetName: string = '';
  @State commentDraft: string = '';
  @State commentSending: boolean = false;
  private commentLikeBusyIds: Set<string> = new Set();
  private postLikeBusyIds: Set<string> = new Set();
  private detailPostId: string = '';
  private detailReqSeq: number = 0;
  private commentCursor: Object | null = null;
  @State commentMoreLoading: boolean = false;
  private searchSeq: number = 0;

  // 话题页：某个话题/圈子的最新动态
  @State topicId: string = '';
  @State topicName: string = '';
  @State topicInfo: TopicUi | null = null;
  @State topicExpanded: boolean = false;
  private mentionSeq: number = 0;
  @State mentionFaces: Map<string, string> = new Map<string, string>();
  private mentionQueue: string[] = [];
  private fetchingFaces: Set<string> = new Set<string>();
  @State avatarMoving: boolean = false;
  @State avatarX: number = 0;
  @State avatarY: number = 0;
  @State avatarScale: number = 1;
  @State avatarPicture: string = '';
  @State avatarLabel: string = '';
  private avatarSequence: number = 0;
  @State topicPosts: PostUi[] = [];
  @State topicLoading: boolean = false;
  @State topicLoadingMore: boolean = false;
  @State topicError: string = '';
  @State topicHasMore: boolean = true;
  private topicCursor: Object | null = null;
  private topicReqSeq: number = 0;
  private topicScroller: Scroller = new Scroller();

  // 用户主页
  @State userProfile: UserUi = emptyUserUi();
  @State userLoading: boolean = false;
  @State userError: string = '';
  @State userPosts: PostUi[] = [];
  @State userPostsLoading: boolean = false;
  @State userPostsHasMore: boolean = false;
  @State userFollowBusy: boolean = false;
  private userPostsCursor: Object | null = null;
  @State userPostsFailed: boolean = false;
  private userPostsSource: PostDataSource = new PostDataSource();
  private userPostsSeq: number = 0;
  private userReqSeq: number = 0;
  private userScroller: Scroller = new Scroller();

  // 关注 / 粉丝列表
  @State userListTitle: string = '';
  @State userListUsers: UserUi[] = [];
  @State userListLoading: boolean = false;
  @State userListHasMore: boolean = false;
  @State userListError: string = '';
  @State userListLoadingMore: boolean = false;
  private userListCursor: Object | null = null;
  private userListKind: string = 'following';
  private userListUsername: string = '';
  private userListSeq: number = 0;
  private userListScroller: Scroller = new Scroller();

  // 发动态
  @State composeText: string = '';
  @State composeTopicId: string = '';
  @State composeTopicName: string = '';
  @State composeSending: boolean = false;
  @State composeImages: string[] = [];
  @State composeTopicPickerOpen: boolean = false;
  private pickerAnchorX: number = 44;
  private pickerAnchorY: number = 340;
  private detailFromComment: boolean = false;

  private pickerTransition(): TransitionEffect {
    if (!this.animEnabled) { return TransitionEffect.IDENTITY; }
    return TransitionEffect.scale({ x: 0.22, y: 0.1 })
      .combine(TransitionEffect.translate({ x: this.pickerAnchorX - this.pageWidth / 2,
        y: this.pickerAnchorY - this.pageHeight * 0.66 }))
      .combine(TransitionEffect.OPACITY).animation({ duration: 320, curve: Curve.FastOutSlowIn });
  }

  private panelTransition(x: string, y: string): TransitionEffect {
    if (!this.animEnabled) { return TransitionEffect.IDENTITY; }
    return TransitionEffect.scale({ x: 0.14, y: 0.14, centerX: x, centerY: y })
      .combine(TransitionEffect.OPACITY).animation({ duration: 300, curve: Curve.FastOutSlowIn });
  }
  @State composeTopicKeyword: string = '';
  @State composeTopicSearching: boolean = false;
  @State composeTopicResults: TopicUi[] = [];
  @State recentTopics: TopicUi[] = [];
  private composePrefs: preferences.Preferences | null = null;
  private composeTopicSearchSeq: number = 0;

  // 转发动态二级界面（覆盖层：保留当前页面与滚动位置，返回即关闭）
  @State repostOpen: boolean = false;
  @State repostTarget: PostUi = emptyPostUi();
  @State repostText: string = '';
  @State repostSending: boolean = false;

  private appVersion(): string {
    try {
      return '枝间  v' + bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName;
    } catch (_) {
      return '枝间';
    }
  }

  aboutToAppear(): void {
    try {
      // 键盘弹起时缩放页面，保证详情页底部评论栏、转发页底部按钮等始终显示在键盘上方
      this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch (err) {
    }
    this.detectSystemTheme();
    this.watchNetwork();
    this.loadSettings().then(() => {
      this.initGlass();
      this.updateSystemBars();
      this.boot();
    }).catch(() => {
      this.initGlass();
      this.updateSystemBars();
      this.boot();
    });
  }

  private async loadSettings(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.settingsPrefs = await preferences.getPreferences(ctx, 'jike_settings');
      const themeVal: preferences.ValueType = await this.settingsPrefs.get('theme', 'system');
      if (themeVal === 'system' || themeVal === 'light' || themeVal === 'dark') {
        this.themeMode = themeVal as string;
      }
      const accentVal = await this.settingsPrefs.get('accent', 'forest');
      if (typeof accentVal === 'string') { this.accentStyle = paletteFor(accentVal).key; }
      this.showStories = (await this.settingsPrefs.get('showStories', true)) !== false;
      this.autoHideBar = (await this.settingsPrefs.get('autoHideBar', false)) === true;
      const animVal: preferences.ValueType = await this.settingsPrefs.get('anim', true);
      if (typeof animVal === 'boolean') {
        this.animEnabled = animVal as boolean;
      }
    } catch (err) {
      // 读取设置失败时使用默认值
    }
  }

  private persistSetting(key: string, value: preferences.ValueType): void {
    if (this.settingsPrefs === null) {
      return;
    }
    this.settingsPrefs.put(key, value).then(() => {
      if (this.settingsPrefs !== null) {
        this.settingsPrefs.flush().catch(() => {
        });
      }
    }).catch(() => {
    });
  }

  private watchNetwork(): void {
    try {
      this.offline = !connection.hasDefaultNetSync();
      const monitor = connection.createNetConnection();
      this.network = monitor;
      monitor.on('netLost', () => { this.networkChanged(); });
      monitor.on('netAvailable', () => { this.networkChanged(); });
      monitor.on('netCapabilitiesChange', () => { this.networkChanged(); });
      monitor.register(() => { this.networkChanged(); });
    } catch (_) {
      // 网络监听失败时保留正常请求和各页的手动重试。
    }
  }

  private networkChanged(): void {
    if (!this.network) { return; }
    if (this.networkTimer !== -1) { clearTimeout(this.networkTimer); }
    // 在 Wi-Fi 与移动网络切换期间，等待默认路由稳定。
    this.networkTimer = setTimeout(() => {
      this.networkTimer = -1;
      this.checkNetwork(false);
    }, 450);
  }

  private checkNetwork(manual: boolean): void {
    let connected = true;
    try {
      connected = connection.hasDefaultNetSync();
      if (connected) {
        const caps = connection.getNetCapabilitiesSync(connection.getDefaultNetSync()).networkCap;
        if (caps && caps.includes(connection.NetCap.NET_CAPABILITY_PORTAL)) { connected = false; }
      }
    } catch (_) {
      if (!manual) { return; }
    }
    const restore = this.offline || this.pendingReconnect;
    this.offline = !connected;
    if (!connected) {
      this.cancelPaging();
      if (manual) { this.toast('仍未联网，请检查无线网络或移动数据'); }
      return;
    }
    if (!manual && !restore) { return; }
    this.pendingReconnect = !this.pageActive;
    if (this.pageActive) { this.resumeOnline(); }
  }

  private resumeOnline(): void {
    if (this.screen === 'login') {
      this.smsError = '';
      this.loginError = '';
      return;
    }
    if (this.screen === 'boot') { return; }
    if (!this.myUsername()) { this.refreshProfile(); }
    if (!this.feed.length && !this.feedLoading) { this.loadFeed(true); }
    if (this.showStories && !this.storiesLoaded && !this.storiesLoading) { this.loadStories(true); }
    if (!this.notices.length && !this.noticesLoading) { this.loadNotifications(true); }
    if (this.activeTab === 1 && !this.discoverPosts.length && !this.discoverLoading) { this.loadDiscover(true); }
    if (this.screen === 'user' && this.userError && this.userProfile.username) {
      this.loadUserProfile(this.userProfile.username, ++this.userReqSeq);
    } else if (this.screen === 'user' && this.userPostsFailed) {
      this.loadUserPosts(this.userProfile.username, this.userPostsCursor === null);
    } else if (this.activeTab === 3 && this.myPostsFailed) {
      this.loadMoreMyPosts();
    } else {
      this.schedulePaging();
    }
  }
  // 让状态栏/底部手势条跟随应用深浅色，避免深色界面顶部出现白条
  private readInsets(): void {
    const win = this.chromeWindow;
    if (!win) { return; }
    try {
      const ui = this.getUIContext();
      const system = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const cutout = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const indicator = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      this.statusInset = ui.px2vp(Math.max(system.topRect.height, cutout.topRect.height));
      this.gestureInset = ui.px2vp(Math.max(system.bottomRect.height, indicator.bottomRect.height));
    } catch (_) {}
  }
  private updateSystemBars(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const dark: boolean = this.darkNow();
      // 同步应用级深浅色，让系统状态栏/导航栏和系统材质也跟随切换（跟随系统时交还系统决定）
      if (this.themeMode === 'dark') {
        ctx.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else if (this.themeMode === 'light') {
        ctx.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else {
        ctx.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      }
      const chromeDark: boolean = dark || this.previewOpen || this.storyOpen || this.videoOpen;
      const epoch = ++this.chromeEpoch;
      const barColor = '#00000000';
      const props: window.SystemBarProperties = {
        statusBarColor: barColor,
        enableStatusBarAnimation: false,
        statusBarContentColor: chromeDark ? '#FFFFFF' : '#000000',
        navigationBarColor: barColor,
        navigationBarContentColor: chromeDark ? '#FFFFFF' : '#000000'
      };
      window.getLastWindow(ctx).then(async (win: window.Window) => {
        if (epoch !== this.chromeEpoch) { return; }
        if (this.chromeWindow !== win) {
          this.chromeWindow?.off('avoidAreaChange', this.onAvoidArea);
          this.chromeWindow = win;
          win.on('avoidAreaChange', this.onAvoidArea);
          await win.setWindowLayoutFullScreen(true).catch(() => {});
        }
        if (epoch !== this.chromeEpoch) { return; }
        this.readInsets();
        try { win.setWindowBackgroundColor(this.pageBg()); } catch (_) {}
        await win.setWindowSystemBarProperties(props);
      }).catch(() => {});
    } catch (err) {
    }
  }

  // 系统返回键/手势：优先关闭预览层，再按页面层级回退，而不是直接退出到桌面
  onBackPress(): boolean {
    if (this.browserAddress) {
      this.browserBack();
      return true;
    }
    if (this.videoOpen) {
      this.closeVideo();
      return true;
    }
    if (this.previewOpen) {
      this.closePreview();
      return true;
    }
    if (this.composeTopicPickerOpen) {
      this.dismissTopicPicker();
      return true;
    }
    if (this.storyOpen && this.storySheetMode !== '') {
      this.closeStorySheet();
      return true;
    }
    if (this.storyComposeOpen) {
      this.cancelStoryCompose();
      return true;
    }
    if (this.storyOpen) {
      this.closeStory();
      return true;
    }
    if (this.repostOpen) {
      this.cancelRepost();
      return true;
    }
    if (this.screenStack.length > 1 || this.screen === 'detail' || this.screen === 'topic' || this.screen === 'search' ||
      this.screen === 'user' || this.screen === 'userList' || this.screen === 'compose' || this.screen === 'settings') {
      this.handleScreenBack();
      return true;
    }
    if (this.screen === 'main' && this.activeTab !== 0) {
      this.switchTab(0);
      return true;
    }
    return false;
  }

  private detectSystemTheme(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.systemDark = ctx.resourceManager.getConfigurationSync().colorMode ===
        resourceManager.ColorMode.DARK;
    } catch (err) {
      this.systemDark = false;
    }
  }

  private darkNow(): boolean {
    if (this.themeMode === 'dark') {
      return true;
    }
    if (this.themeMode === 'light') {
      return false;
    }
    return this.systemDark;
  }

  // 文本/图标语义色：浅色值 → 深色模式对应值
  private tc(light: string): string {
    if (!this.darkNow()) {
      return light === '#111111' && !this.isYellow() ? '#172D28' : light;
    }
    if (light === '#111111') { return '#FFFFFF'; }
    if (light === '#333333') { return '#F2F2F7'; }
    if (light === '#444444') { return '#E5E5EA'; }
    if (light === '#555555') { return '#E5E5EA'; }
    if (light === '#2E7D32') { return '#66D97A'; }
    if (light === '#666666') { return '#D1D1D6'; }
    if (light === '#888888') { return '#C7C7CC'; }
    if (light === '#999999') { return '#AEAEB2'; }
    if (light === '#AAAAAA') { return '#98989F'; }
    if (light === '#0A59F7') { return '#6EA8FF'; }
    if (light === '#D93025') { return '#FF6B60'; }
    if (light === '#E5484D') { return '#FF6B6B'; }
    return light;
  }

  private pc(light: string, dark: string): string {
    return this.darkNow() ? dark : light;
  }

  private isYellow(): boolean {
    return this.accentStyle === 'yellow';
  }

  private pageBg(): string {
    return this.pc('#FFFFFF', this.isYellow() ? '#000000' : '#101B18');
  }

  private accentBg(): string {
    const palette = paletteFor(this.accentStyle);
    return this.darkNow() ? palette.dark : palette.light;
  }

  private onAccent(): string {
    if (this.isYellow()) { return this.pc('#111111', '#FFFFFF'); }
    return this.darkNow() ? '#142320' : '#FFFFFF';
  }

  private accentInk(): string {
    return this.isYellow() ? this.pc('#8A6D00', '#E5C543') : this.accentBg();
  }

  private accentShadow(): string {
    return this.isYellow() ? '#40FFD60A' : '#35' + this.accentBg().slice(1);
  }

  private accentSoftBg(): string {
    const palette = paletteFor(this.accentStyle);
    return this.darkNow() ? palette.softDark : palette.softLight;
  }

  private accentCoral(): string {
    return this.isYellow() ? '#FF9F0A' : '#FF805F';
  }

  private accentCoralInk(): string {
    return this.isYellow() ? this.accentInk() : this.pc('#AC4425', '#FFB39B');
  }

  private accentCoralBg(): string {
    return this.isYellow() ? this.pc('#FFF6D6', '#3A3320') : this.pc('#FFEAE1', '#482B22');
  }

  private accentRingShadow(): string {
    return '#48' + this.accentBg().slice(1);
  }

  private storyRingShadow(): string {
    return this.darkNow() ? '#4D000000' : '#30' + this.accentCoral().slice(1);
  }
  // 长列表正文使用实体背景，玻璃材质用于悬浮控件和弹层。
  private cardBg(): string {
    return this.darkNow() ? (this.isYellow() ? '#1C1C1E' : '#172D28') : '#FFFFFF';
  }

  private cardBlur(): BlurStyle {
    return BlurStyle.NONE;
  }

  private cardBorder(): string {
    return this.darkNow() ? '#00000000' : '#00000000';
  }

  private cardShadow(): string {
    return this.darkNow() ? '#00000000' : '#0A101828';
  }

  private barBg(): string {
    const d: boolean = this.darkNow();
    return d ? '#331C1C1E' : '#33F4F6FA';
  }

  private barBorder(): string {
    return this.darkNow() ? '#59FFFFFF' : '#F2FFFFFF';
  }

  private panelBg(): string {
    const d: boolean = this.darkNow();
    return d ? '#4D1C1C1E' : '#4DF6F7FA';
  }
  private applyTheme(mode: string): void {
    if (this.themeMode === mode) { return; }
    this.themeMode = mode;
    this.persistSetting('theme', mode);
    this.initGlass();
    this.updateSystemBars();
  }

  private applyAccent(style: string): void {
    if (this.accentStyle === style) { return; }
    this.accentStyle = style;
    this.persistSetting('accent', style);
    this.updateSystemBars();
  }

  private setShowStories(enabled: boolean): void {
    this.showStories = enabled;
    this.persistSetting('showStories', enabled);
    this.resetFeedHeader();
    if (!enabled) {
      this.storiesSeq++;
      this.storiesLoading = false;
      this.storiesLoaded = false;
      this.storyGroups = [];
      if (this.storyOpen) { this.closeStory(); }
    } else if (this.profileLoaded && !this.storiesLoaded) {
      this.loadStories(true);
    }
  }

  private setAutoHideBar(enabled: boolean): void {
    this.autoHideBar = enabled;
    this.resetBar();
    this.persistSetting('autoHideBar', enabled);
  }

  private resetBar(): void {
    if (this.barTimer !== -1) { clearTimeout(this.barTimer); }
    this.barTimer = -1;
    this.barMoving = false;
    this.barHidden = false;
  }

  private barScrolling(tab: number, moving: boolean): void {
    if (tab !== this.activeTab || !this.pageActive || this.screen !== 'main') { return; }
    this.barMoving = moving;
    if (!this.autoHideBar) { return; }
    if (moving) {
      if (this.barTimer !== -1) { clearTimeout(this.barTimer); this.barTimer = -1; }
      this.barHidden = true;
    } else if (this.barHidden && this.barTimer === -1) {
      this.barTimer = setTimeout(() => {
        this.barTimer = -1;
        if (!this.barMoving && this.activeTab === tab && this.screen === 'main') {
          this.barHidden = false;
        }
      }, 600);
    }
  }
  private resetSettings(): void {
    this.themeMode = 'system';
    this.accentStyle = 'forest';
    this.animEnabled = true;
    this.setShowStories(true);
    this.setAutoHideBar(false);
    this.persistSetting('theme', 'system');
    this.persistSetting('accent', 'forest');
    this.persistSetting('anim', true);
    this.initGlass();
    this.updateSystemBars();
    this.toast('已恢复默认设置');
  }

  // 页面切换动效（可在设置里关闭）
  private scaleTransition(from: number): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.OPACITY
      .combine(TransitionEffect.scale({ x: from, y: from }))
      .animation({ duration: 240, curve: Curve.FastOutSlowIn });
  }

  private slideXTransition(): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.translate({ x: 32 })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: 210, curve: Curve.FastOutSlowIn });
  }

  private slideYTransition(): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.translate({ y: 48 })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: 230, curve: Curve.FastOutSlowIn });
  }

  private tabTransition(): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 8 })),
      TransitionEffect.OPACITY
    ).animation({ duration: 180, curve: Curve.FastOutSlowIn });
  }
  private navigationMaterial(panel: boolean = false): uiMaterial.ImmersiveMaterial {
    const style = uiMaterial.ImmersiveStyle.ULTRA_THIN;
    const tint = this.darkNow() ? (panel ? '#5917191D' : '#3D17191D') : (panel ? '#61FFFFFF' : '#40FFFFFF');
    return new uiMaterial.ImmersiveMaterial({
      style: style, materialColor: tint, applyShadow: true, interactive: true,
      lightEffect: { color: Color.White }
    });
  }

  private navigationGlass(): BackgroundEffectOptions {
    if (this.hasGlass) { return { radius: 0, color: Color.Transparent }; }
    return {
      radius: 14, saturation: this.darkNow() ? 1.45 : 1.85, brightness: 1,
      color: this.darkNow() ? '#70202428' : '#61FFFFFF'
    };
  }

  private surfaceBlur(): BlurStyle {
    return this.hasGlass ? BlurStyle.NONE : BlurStyle.COMPONENT_THIN;
  }

  private initGlass(): void {
    this.hasGlass = false;
    this.glassBar = undefined;
    this.glassPanel = undefined;
    if (!this.supportsFloatingMaterial) { return; }
    try {
      this.glassBar = this.navigationMaterial();
      this.glassPanel = this.navigationMaterial(true);
      this.hasGlass = true;
    } catch (_) {
      this.glassBar = undefined;
      this.glassPanel = undefined;
    }
  }

  // 材质参数参与 ArkUI 刷新，避免切换深浅色后保留上次的材质。
  private surfaceMaterial(dark: boolean, panel: boolean = false): uiMaterial.ImmersiveMaterial | undefined {
    if (!this.hasGlass) { return undefined; }
    return panel ? this.glassPanel : this.glassBar;
  }

  @Builder
  GlassButton(icon: Resource, label: string, action: () => void) {
    Button({ type: ButtonType.Circle, stateEffect: true }) {
      SymbolGlyph(icon).fontSize(21).fontColor([this.tc('#111111')]).fontWeight(FontWeight.Medium)
    }.width(44).height(44).padding(0).borderRadius(22).accessibilityText(label)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.pc('#66EFF3F8', '#52343941'))
      .backgroundBlurStyle(this.surfaceBlur())
      .linearGradient({ angle: 150, colors: this.hasGlass ? [['#00000000', 0], ['#00000000', 1]] :
        (this.darkNow() ? [['#54FFFFFF', 0], ['#0AFFFFFF', 0.45], ['#03000000', 0.72], ['#24FFFFFF', 1]] :
        [['#FCFFFFFF', 0], ['#75FFFFFF', 0.48], ['#1CACC0CF', 0.76], ['#EDFFFFFF', 1]]) })
      .border({ width: 1, color: this.darkNow() ? '#4DFFFFFF' : '#E6FFFFFF' })
      .shadow({ radius: this.hasGlass ? 0 : 11, color: this.pc('#3118293C', '#80000000'), offsetY: 4 })
      .systemMaterial(this.surfaceMaterial(this.darkNow()))
      .onClick(() => { action(); })
  }

  onPageHide(): void {
    this.resetBar();
    this.cancelPaging();
    this.pageActive = false;
    if (this.videoOpen) { this.closeVideo(); }
    if (this.previewClosing) { this.finishPreview(this.previewSequence); }
    this.resetStoryFlight();
    this.stopSmsTimer();
  }

  onPageShow(): void {
    this.pageActive = true;
    if (this.network) { this.checkNetwork(false); }
    this.schedulePaging();
    this.syncSmsTimer();
  }

  aboutToDisappear(): void {
    this.pageActive = false;
    this.chromeEpoch++;
    this.chromeWindow?.off('avoidAreaChange', this.onAvoidArea);
    this.chromeWindow = null;
    this.resetBar();
    this.cancelPaging();
    if (this.networkTimer !== -1) { clearTimeout(this.networkTimer); }
    if (this.network) {
      const monitor = this.network;
      this.network = null;
      try { monitor.unregister(() => {}); } catch (_) {}
    }
    this.cancelFeedRefresh();
    if (this.videoOpen) { this.closeVideo(); }
    this.stopPolling();
    this.stopSmsTimer();
    this.resetStoryFlight();
  }

  /* ------------------------------ 启动与登录 ------------------------------ */

  private async boot(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await JikeApi.get().init(context);
      if (JikeApi.get().hasToken()) {
        this.startHome();

      } else {
        this.screenStack = ['main'];
        this.screen = 'login';

      }
    } catch (err) {
      const e: Error = err as Error;
      this.screenStack = ['main'];
      this.screen = 'login';
      this.loginError = '初始化失败：' + (e.message !== undefined ? e.message : '未知错误');
    }
  }

  private stopPolling(): void {
    this.qrEpoch++;
    if (this.loginTimer !== -1) {
      clearTimeout(this.loginTimer);
      this.loginTimer = -1;
    }
  }

  private stopSmsTimer(): void {
    if (this.smsTimer !== -1) {
      clearInterval(this.smsTimer);
      this.smsTimer = -1;
    }
  }

  // 按到期时刻计算，切换登录方式或退到后台均不重置冷却时间。
  private syncSmsTimer(): void {
    this.stopSmsTimer();
    const tick = (): void => {
      this.smsCountdown = Math.max(0, Math.ceil((this.smsDeadline - Date.now()) / 1000));
      if (this.smsCountdown === 0) { this.stopSmsTimer(); }
    };
    tick();
    if (this.pageActive && this.loginMode === 'phone' && this.smsCountdown > 0) {
      this.smsTimer = setInterval(tick, 1000);
    }
  }

  private switchLoginMode(mode: string): void {
    if (this.loginMode === mode || this.smsLoginBusy || this.smsSending) {
      return;
    }
    this.blurInput();
    this.loginMode = mode;
    this.syncSmsTimer();
    this.loginError = '';
    this.smsError = '';
    if (mode === 'phone') {
      this.stopPolling();
      this.loginBusy = false;
      this.loginStatus = '';
      this.qrPayload = '';
    }
  }

  private localPhone(value: string): string {
    let result = '';
    for (let i = 0; i < value.length; i++) {
      const n = value.charCodeAt(i);
      result += n >= 65296 && n <= 65305 ? String(n - 65296) : value.charAt(i);
    }
    return result.replace(/[\s\-()]/g, '').replace(/^(\+86|0086|86)(?=1\d{10}$)/, '');
  }
  private isValidPhone(phone: string): boolean {
    return /^1[3-9]\d{9}$/.test(phone);
  }

  private async sendSms(): Promise<void> {
    if (this.offline) { this.smsError = '当前无网络，请联网后重试'; return; }
    const phone = this.localPhone(this.phoneNumber);
    if (!this.isValidPhone(phone)) {
      this.smsError = '请输入正确的 11 位手机号';
      return;
    }
    if (this.smsSending || this.smsLoginBusy || this.smsCountdown > 0) {
      return;
    }
    this.smsSending = true;
    this.smsError = '';
    this.smsStatus = '';
    try {
      await JikeApi.get().sendSmsCode('+86', phone);
      this.smsStatus = '请求已受理，若未收到请检查拦截记录或改用扫码登录';
      this.smsDeadline = Date.now() + 60000;
      this.syncSmsTimer();
    } catch (err) {
      const e: Error = err as Error;
      this.smsError = this.offline ? '当前无网络，请联网后重试' :
        '发送失败：' + (e.message?.startsWith('网络请求失败') ? '无法连接短信服务，请检查网络后重试' : e.message || '未知错误');
    }
    this.smsSending = false;
  }

  private async loginBySms(): Promise<void> {
    if (this.offline) { this.smsError = '当前无网络，请联网后重试'; return; }
    const phone = this.localPhone(this.phoneNumber);
    const code: string = this.smsCode.trim();
    if (!this.isValidPhone(phone)) {
      this.smsError = '请输入正确的 11 位手机号';
      return;
    }
    if (!/^\d{4,6}$/.test(code)) {
      this.smsError = '请输入收到的短信验证码';
      return;
    }
    if (this.smsLoginBusy || this.smsSending) {
      return;
    }
    this.smsStatus = '';
    this.smsLoginBusy = true;
    this.smsError = '';
    try {
      await JikeApi.get().loginWithSmsCode('+86', phone, code);
      this.stopSmsTimer();
      this.smsDeadline = 0;
      this.smsCountdown = 0;
      this.smsLoginBusy = false;
      this.phoneNumber = '';
      this.smsCode = '';
      this.smsStatus = '';
      this.onLoggedIn();
    } catch (err) {
      const e: Error = err as Error;
      this.smsError = '登录失败：' + (e.message !== undefined ? e.message : '未知错误');
      this.smsLoginBusy = false;
    }
  }

  private startQrLogin(): void {
    if (this.offline) { this.loginError = '请联网后获取二维码'; return; }
    if (this.loginBusy && this.qrPayload === '') {
      return;
    }
    this.loginBusy = true;
    this.loginError = '';
    this.loginStatus = '';
    this.qrPayload = '';
    this.stopPolling();
    this.createSessionAndPoll(this.qrEpoch);
  }

  private async createSessionAndPoll(epoch: number): Promise<void> {
    try {
      const uuid: string = await JikeApi.get().createLoginSession();
      if (epoch !== this.qrEpoch) { return; }
      const scanUrl: string = 'https://www.okjike.com/account/scan?uuid=' + encodeURIComponent(uuid);
      this.qrPayload = 'jike://page.jk/web?url=' + encodeURIComponent(scanUrl) +
        '&displayHeader=false&displayFooter=false';
      this.loginStatus = '二维码约 2 分钟内有效';
      this.schedulePoll(uuid, epoch);
    } catch (err) {
      if (epoch !== this.qrEpoch) { return; }
      const e: Error = err as Error;
      this.loginError = '生成二维码失败：' + (e.message !== undefined ? e.message : '未知错误');
      this.loginStatus = '';
      this.loginBusy = false;
    }
  }

  // 串行轮询，切换方式、重新生成和退出页面时让旧会话失效。
  private schedulePoll(uuid: string, epoch: number): void {
    this.loginTimer = setTimeout(() => {
      this.loginTimer = -1;
      this.checkLogin(uuid, epoch);
    }, 2000);
  }

  private async checkLogin(uuid: string, epoch: number): Promise<void> {
    if (epoch !== this.qrEpoch) { return; }
    try {
      const result = await JikeApi.get().awaitLogin(uuid, () => epoch === this.qrEpoch);
      if (epoch !== this.qrEpoch) { return; }
      if (result.state === 'confirmed') {
        this.onLoggedIn();
        return;
      }
      if (result.state === 'expired') {
        this.stopPolling();
        this.qrPayload = '';
        this.loginError = result.message;
        this.loginStatus = '';
        this.loginBusy = false;
        return;
      }
      this.loginError = result.state === 'error' ? result.message : '';
    } catch (err) {
      if (epoch !== this.qrEpoch) { return; }
      const e = err as Error;
      this.loginError = e.message || '登录轮询失败';
    }
    this.schedulePoll(uuid, epoch);
  }

  private startHome(): void {
    this.sessionEpoch++;
    this.screenStack = ['main'];
    this.resumes = [];
    this.screen = 'main';
    this.activeTab = 0;
    this.resetFeedHeader();
    if (this.offline) { return; }
    this.refreshProfile();
    this.loadFeed(true);
    if (this.showStories) { this.loadStories(true); }
    this.loadNotifications(true);
  }
  private onLoggedIn(): void {
    this.stopPolling();
    this.stopSmsTimer();
    this.phoneNumber = '';
    this.smsCode = '';
    this.smsStatus = '';
    this.loginBusy = false;
    this.loginStatus = '';
    this.loginError = '';
    this.qrPayload = '';
    this.startHome();

    this.toast('登录成功');
  }

  private async doLogout(): Promise<void> {
    this.blurInput();
    this.resetBar();
    this.cancelPaging();
    this.stopPolling();
    this.resetStoryFlight();
    this.sessionEpoch++;
    this.profileSeq++;
    this.visitorReqSeq++;
    this.storiesSeq++;
    this.discoverSeq++;
    this.myPostsSeq++;
    this.topicReqSeq++;
    this.userReqSeq++;
    this.userPostsSeq++;
    this.userListSeq++;
    this.composeTopicSearchSeq++;
    this.accountKey = '';
    this.mentionSeq++;
    this.mentionFaces.clear();
    this.mentionQueue = [];
    this.fetchingFaces.clear();
    this.cancelAvatarMove();
    this.preferencesReady = null;
    this.composePrefs = null;
    this.profileFields = [];
    this.hiddenProfile = [];
    this.profileDraft = [];
    this.profileOptions = false;
    this.profileEditor = false;
    this.profileSaving = false;
    this.sectionEpoch++;
    this.sectionOffset = 0;
    this.sectionOpacity = 1;
    this.closeBrowser();
    this.closeVideo();
    this.commentImage = '';
    this.seenDiscover = false;
    this.seenNotices = false;
    this.seenMe = false;
    this.feedRefreshing = false;
    this.composeText = '';
    this.recentSearches = [];
    this.bookmarks = [];
    this.fetchingSaved.clear();
    this.sectionPositions = [-1, -1, -1];
    this.sectionRows = [-1, -1, -1];
    this.sectionInsets = [0, 0, 0];
    this.profileBeforeEdit = [];
    this.meSection = 0;
    this.bookmarkWriting = false;
    this.composeTopicId = '';
    this.composeTopicName = '';
    this.composeImages = [];
    this.composeTopicResults = [];
    this.composeTopicKeyword = '';
    this.composeTopicSearching = false;
    this.composeTopicPickerOpen = false;
    this.recentTopics = [];
    this.visitorHistoryLoaded = false;
    this.visitorHistory = [];
    this.visitorLoading = false;
    this.visitorLoaded = false;
    this.visitorError = '';
    this.profilePostTotal = -1;
    this.myPostsFailed = false;
    this.mineKeys.clear();
    this.discoverCursors.clear();
    this.noticeCursors.clear();
    this.topicCursors.clear();
    this.userListCursors.clear();
    this.userKeys.clear();
    this.bookmarkQuery = '';
    this.userPostsFailed = false;
    this.userPostsSource.setItems([]);
    this.myPostsCursor = null;
    this.myPostsHasMore = false;
    this.myPostsLoadingMore = false;
    this.discoverLoaded = false;
    this.discoverPosts = [];
    this.discoverSource.setItems([]);
    this.discoverTopics = [];
    this.discoverLoading = false;
    this.discoverLoadingMore = false;
    this.discoverCursor = null;
    this.storyGroups = [];
    this.storyViewerUserId = '';
    this.storyViewerName = '';
    this.storyViewerAvatar = '';
    this.storyComposeUri = '';
    this.storyComposeText = '';
    this.storySheetMode = '';
    this.pendingStoryLikes.clear();
    this.storyLikeBusy = false;
    this.storyOpen = false;
    this.storyPublishing = false;
    this.storyCommentsSeq++;
    this.storyCommentsLoading = false;
    this.repostSending = false;
    this.repostOpen = false;
    this.storyComposeOpen = false;
    this.storyViewerStories = [];
    this.storyComments = [];
    this.storiesLoading = false;
    this.storiesLoaded = false;
    this.userProfile = emptyUserUi();
    this.userListUsers = [];
    this.userPosts = [];
    this.topicPosts = [];
    this.commentDraft = '';
    this.replyTargetId = '';
    this.replyTargetName = '';
    this.repostText = '';
    this.repostTarget = emptyPostUi();
    this.keyword = '';
    this.previewUrls = [];
    this.previewThumbs = [];
    this.previewSrc = '';
    this.previewOpen = false;
    this.previewClosing = false;
    this.previewZoom = 1;
    this.previewPanX = 0;
    this.previewPanY = 0;
    this.previewDragX = 0;
    this.previewDragY = 0;
    this.heroScale = 1;
    this.heroX = 0;
    this.heroY = 0;
    this.backdropAlpha = 0;
    this.discoverRefreshing = false;
    this.noticesRefreshing = false;
    this.meRefreshing = false;
    this.userRefreshing = false;
    this.pendingPreviewIndex = -1;
    this.heroAlpha = 0;
    this.previewPullX = 0;
    this.postCardHeights.clear();
    this.resumes = [];
    this.noticeCategory = 'all';
    await JikeApi.get().logout();
    this.detailReqSeq = this.detailReqSeq + 1;
    this.searchSeq = this.searchSeq + 1;
    this.feedLoading = false;
    this.noticesLoading = false;
    this.searching = false;
    this.detailLoading = false;
    this.commentMoreLoading = false;
    this.commentSending = false;
    this.myPostsLoading = false;
    this.composeSending = false;
    this.postLikeBusyIds.clear();
    this.commentLikeBusyIds.clear();
    this.cancelFeedRefresh();
    this.feedMoreFailed = false;
    this.feed = [];
    this.feedSource.setItems([]);
    this.postCardHeights.clear();
    this.feedCursor = null;
    this.feedHasMore = true;
    this.feedError = '';
    this.notices = [];
    this.noticeCursor = null;
    this.noticesHasMore = false;
    this.unreadCount = 0;
    this.profile = emptyUserUi();
    this.profileLoaded = false;
    this.myPostsSource.setItems([]);
    this.myPosts = [];
    this.myPostsLoading = false;
    this.myPostsLoaded = false;
    this.searchDone = false;
    this.searchPosts = [];
    this.searchUsers = [];
    this.searchTopics = [];
    this.detail = emptyPostUi();
    this.detailExists = false;
    this.detailComments = [];
    this.loginBusy = false;
    this.loginStatus = '';
    this.loginError = '';
    this.qrPayload = '';
    this.loginMode = 'qr';
    this.phoneNumber = '';
    this.smsCode = '';
    this.smsSending = false;
    this.smsLoginBusy = false;
    this.smsDeadline = 0;
    this.smsCountdown = 0;
    this.smsError = '';
    this.smsStatus = '';
    this.stopSmsTimer();
    this.screenStack = ['main'];
    this.screen = 'login';
  }

  /* ------------------------------ 关注动态 ------------------------------ */

  private async loadFeed(reset: boolean): Promise<void> {
    if (this.offline) { return; }
    if (this.feedLoading) {
      if (reset) {
        this.toast('正在刷新，请稍候');
      }
      return;
    }
    const epoch = this.sessionEpoch;
    this.feedLoading = true;
    const retryBeforeRefresh = this.feedMoreFailed;
    this.feedMoreFailed = false;
    if (reset) { this.feedError = ''; }
    const cursor = reset ? null : this.feedCursor;
    try {
      const page = await JikeApi.get().getFollowingFeed(20, cursor);
      if (epoch !== this.sessionEpoch) { return; }
      // 成功后一起提交列表和游标。失败时保留原列表的下一页位置。
      const merged: PostUi[] = reset ? [] : this.feed.slice();
      const seen: Set<string> = new Set();
      for (const old of merged) { seen.add(old.id); }
      for (const raw of page.posts) {
        const item = toPostUi(raw);
        if (item.id !== '' && !seen.has(item.id)) {
          seen.add(item.id);
          merged.push(item);
        }
      }
      this.feed = merged;
      this.feedSource.setItems(merged);
      this.feedCursor = page.loadMoreKey;
      this.feedHasMore = page.loadMoreKey !== null && page.posts.length > 0 &&
        (reset || JSON.stringify(cursor) !== JSON.stringify(page.loadMoreKey));
      this.feedError = '';
    } catch (err) {
      if (epoch !== this.sessionEpoch) { return; }
      const e: Error = err as Error;
      const msg: string = e.message !== undefined ? e.message : '加载失败';
      if (this.network && !this.offline) { this.checkNetwork(false); }
      if (reset && this.feed.length === 0) {
        this.feedError = msg;
      } else {
        this.feedMoreFailed = !reset || retryBeforeRefresh;
        this.toast((reset ? '刷新失败：' : '加载更多失败：') + msg);
      }
    }
    this.feedLoading = false;
  }

  /* ------------------------------ 关注人的状态（Story） ------------------------------ */

  private async loadStories(reset: boolean = false): Promise<void> {
    if (this.offline) { return; }
    if (!this.showStories || this.storiesLoading) {
      return;
    }
    if (!reset && this.storiesLoaded) {
      return;
    }
    this.storiesLoading = true;
    const seq: number = this.storiesSeq + 1;
    this.storiesSeq = seq;
    try {
      const groups: StoryGroupUi[] = await JikeApi.get().getFollowingStories();
      if (seq !== this.storiesSeq) {
        return;
      }
      this.storyGroups = groups;
      this.storiesLoaded = true;
    } catch (err) {
      // 状态加载失败不打断关注流，保留已有状态
    } finally {
      if (seq === this.storiesSeq) {
        this.storiesLoading = false;
      }
    }
  }

  private activeStory(): StoryUi {
    if (this.storyIndex >= 0 && this.storyIndex < this.storyViewerStories.length) {
      return this.storyViewerStories[this.storyIndex];
    }
    return emptyStoryUi();
  }

  private openStoryGroup(group: StoryGroupUi): void {
    if (this.storyOpen || group.stories.length === 0) {
      return;
    }
    this.blurInput();
    this.resetStoryFlight();
    this.storySheetMode = '';
    this.storyComments = [];
    this.storyCommentsError = '';
    this.storyCommentsLoading = false;
    this.storyLikeBusy = false;
    this.setStoryAuthor(group);
    const reveal = (): void => {
      this.storyOpen = true;
      this.updateSystemBars();
    };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: 280, curve: Curve.FastOutSlowIn }, reveal);
    } else {
      reveal();
    }
    this.markActiveStoryRead();
  }

  private closeStory(): void {
    if (!this.storyOpen) {
      return;
    }
    this.resetStoryFlight();
    this.storySheetMode = '';
    const hide = (): void => {
      this.storyOpen = false;
      this.updateSystemBars();
    };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, hide);
    } else {
      hide();
    }
  }

  private copyStory(s: StoryUi): StoryUi {
    return {
      id: s.id,
      userId: s.userId,
      username: s.username,
      authorName: s.authorName,
      avatarUrl: s.avatarUrl,
      imageUrl: s.imageUrl,
      thumbUrl: s.thumbUrl,
      createdAt: s.createdAt,
      timeText: s.timeText,
      liked: s.liked,
      likeCount: s.likeCount,
      commentCount: s.commentCount,
      viewerCount: s.viewerCount,
      text: s.text
    };
  }

  private replaceStoryInList(list: StoryUi[], updated: StoryUi): StoryUi[] {
    const out: StoryUi[] = [];
    for (const s of list) {
      if (s.id === updated.id) {
        out.push(updated);
      } else {
        out.push(s);
      }
    }
    return out;
  }

  private replaceStoryInGroups(list: StoryGroupUi[], updated: StoryUi): StoryGroupUi[] {
    const out: StoryGroupUi[] = [];
    for (const g of list) {
      const ng: StoryGroupUi = {
        userId: g.userId,
        username: g.username,
        authorName: g.authorName,
        avatarUrl: g.avatarUrl,
        latestAt: g.latestAt,
        latestTimeText: g.latestTimeText,
        stories: this.replaceStoryInList(g.stories, updated),
        unread: g.unread
      };
      out.push(ng);
    }
    return out;
  }

  private applyStoryUpdate(updated: StoryUi): void {
    this.storyViewerStories = this.replaceStoryInList(this.storyViewerStories, updated);
    this.storyGroups = this.replaceStoryInGroups(this.storyGroups, updated);
  }

  private setStoryAuthor(group: StoryGroupUi): void {
    this.storyViewerUserId = group.userId;
    this.storyViewerName = group.authorName || '即友';
    this.storyViewerAvatar = group.avatarUrl || '';
    this.storyViewerStories = group.stories.slice();
    this.storyIndex = 0;
    this.storyLikeBusy = this.pendingStoryLikes?.has(group.stories[0]?.id ?? '') ?? false;
  }

  private switchStoryGroup(group: StoryGroupUi): void {
    if (!this.storyOpen || group.stories.length === 0) {
      return;
    }
    if (group.userId === this.storyViewerUserId) {
      return;
    }
    this.storyCommentsSeq++;
    this.storyCommentCursors.clear();
    this.flyStoryAvatar(group);
    this.setStoryAuthor(group);
    this.storySheetMode = '';
    this.storyComments = [];
    this.storyCommentsError = '';
    this.storyCommentsLoading = false;
    this.markActiveStoryRead();
  }

  private async toggleStoryLike(): Promise<void> {
    const active: StoryUi = this.activeStory();
    if (active.id === '' || this.storyLikeBusy) {
      return;
    }
    const epoch = this.sessionEpoch;
    this.pendingStoryLikes.add(active.id);
    this.storyLikeBusy = true;
    const target: boolean = !active.liked;
    const next: StoryUi = this.copyStory(active);
    next.liked = target;
    next.likeCount = Math.max(0, active.likeCount + (target ? 1 : -1));
    this.applyStoryUpdate(next);
    try {
      await JikeApi.get().likeStory(active.id, target);
    } catch (err) {
      if (epoch !== this.sessionEpoch) { return; }
      this.applyStoryUpdate(active);
      const e = err as Error;
      this.toast('点赞失败：' + (e.message || '请稍后再试'));
    } finally {
      if (epoch === this.sessionEpoch) {
        this.pendingStoryLikes.delete(active.id);
        if (this.activeStory().id === active.id) { this.storyLikeBusy = false; }
      }
    }
  }

  private async loadActiveStoryComments(more: boolean = false, order: string = this.storyOrder): Promise<void> {
    const story = this.activeStory();
    if (!story.id || !this.storyOpen || this.storySheetMode !== 'comments') { return; }
    if (more && (this.storyCommentsLoading || !this.storyCommentsHasMore)) { return; }
    const seq = ++this.storyCommentsSeq;
    this.storyCommentsLoading = true;
    this.storyCommentsError = '';
    if (!more && order === this.storyOrder) {
      this.storyComments = [];
      this.storyCommentCursor = null;
      this.storyCommentsHasMore = false;
    }
    try {
      const page = await JikeApi.get().getStoryComments(story.id, more ? this.storyCommentCursor : null, order);
      if (seq !== this.storyCommentsSeq || !this.storyOpen || this.storySheetMode !== 'comments' ||
        this.activeStory().id !== story.id) { return; }
      const rows: CommentUi[] = more ? this.storyComments.slice() : [];
      const seen = new Set<string>(rows.map((c: CommentUi) => c.id));
      for (const comment of page.comments) {
        if (!comment.id || !seen.has(comment.id)) {
          seen.add(comment.id);
          rows.push(comment);
        }
      }
      this.storyOrder = order;
      this.storyComments = rows;
      this.storyCommentCursor = page.loadMoreKey;
      this.storyCommentsHasMore = this.hasNextPage(this.storyCommentCursors, !more, page.loadMoreKey, page.comments.length);
    } catch (err) {
      if (seq !== this.storyCommentsSeq || !this.storyOpen || this.storySheetMode !== 'comments' ||
        this.activeStory().id !== story.id) { return; }
      if (order !== this.storyOrder) { this.toast('排序加载失败，已保留原顺序'); }
      else { this.storyCommentsError = (err as Error).message || '评论加载失败'; }
    } finally {
      if (seq === this.storyCommentsSeq) { this.storyCommentsLoading = false; }
    }
  }

  private openStorySheet(): void {
    if (!this.storyOpen || this.activeStory().id === '') {
      return;
    }
    this.resetStoryFlight();
    this.storySheetMode = 'comments';
    this.storyOrder = 'LIKES';
    this.loadActiveStoryComments();
  }

  private closeStorySheet(): void {
    if (this.storySheetMode === '') {
      return;
    }
    this.storySheetMode = '';
    this.storyCommentsSeq++;
    this.storyCommentsLoading = false;
  }

  private openUserFromStory(username: string, screenName: string, photo: string = '', area?: Area): void {
    if (username === '') {
      this.toast('无法查看该用户');
      return;
    }
    this.closeStory();
    const epoch = this.sessionEpoch;
    setTimeout(() => {
      if (epoch === this.sessionEpoch && this.screen === 'main' && !this.storyOpen) {
        this.openUser(username, screenName, photo, area);
      }
    }, this.animEnabled ? 220 : 0);
  }

  private resetStoryFlight(): void {
    this.storyFlight++;
    this.storyAvatarX = 0;
    this.storyAvatarY = 0;
  }

  // 在同一个窗口中量取两个头像中心，横向滚动后也从实际点中的头像出发。
  private flyStoryAvatar(group: StoryGroupUi): void {
    this.resetStoryFlight();
    if (!this.animEnabled) { return; }
    const flight = this.storyFlight;
    try {
      const ui = this.getUIContext();
      const source = ui.getComponentUtils().getRectangleById('storySource_' + group.userId);
      const dest = ui.getComponentUtils().getRectangleById('storyAuthor');
      if (!source.size.width || !dest.size.width) { return; }
      this.storyAvatarX = ui.px2vp(source.windowOffset.x - dest.windowOffset.x + (source.size.width - dest.size.width) / 2);
      this.storyAvatarY = ui.px2vp(source.windowOffset.y - dest.windowOffset.y + (source.size.height - dest.size.height) / 2);
      ui.postFrameCallback(new NextFrame(() => {
        if (flight !== this.storyFlight || !this.storyOpen) { return; }
        ui.animateTo({ duration: 380, curve: curves.interpolatingSpring(0, 1, 315, 30) }, () => {
          this.storyAvatarX = 0;
          this.storyAvatarY = 0;
        });
      }));
    } catch (_) {
      this.resetStoryFlight();
    }
  }

  private markActiveStoryRead(): void {
    const active: StoryUi = this.activeStory();
    if (active.id !== '') {
      JikeApi.get().markStoryRead(active.id).then(() => {
      }).catch(() => {
      });
    }
  }

  private changeStory(index: number): void {
    if (index < 0 || index >= this.storyViewerStories.length) {
      return;
    }
    this.storyIndex = index;
    this.storyLikeBusy = this.pendingStoryLikes.has(this.activeStory().id);
    this.markActiveStoryRead();
  }

  private nextStory(): void {
    if (!this.storyOpen) {
      return;
    }
    if (this.storyIndex + 1 < this.storyViewerStories.length) {
      this.changeStory(this.storyIndex + 1);
    }
  }

  private prevStory(): void {
    if (this.storyOpen && this.storyIndex > 0) { this.changeStory(this.storyIndex - 1); }
  }

  private async pickStoryPhoto(): Promise<void> {
    if (this.storyPublishing) {
      return;
    }
    const epoch = this.sessionEpoch;
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const result = await picker.select(options);
      if (epoch !== this.sessionEpoch || this.screen !== 'main') { return; }
      if (result.photoUris !== undefined && result.photoUris.length > 0) {
        this.blurInput();
        this.storyComposeUri = result.photoUris[0];
        this.storyComposeText = '';
        const show = (): void => {
          this.storyComposeOpen = true;
        };
        if (this.animEnabled) {
          this.getUIContext().animateTo({ duration: 240, curve: Curve.FastOutSlowIn }, show);
        } else {
          show();
        }
      }
    } catch (err) {
      const e: Error = err as Error;
      this.toast('选择图片失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
  }

  private cancelStoryCompose(): void {
    if (this.storyPublishing) {
      this.toast('正在发布状态，请稍候');
      return;
    }
    this.blurInput();
    const hide = (): void => {
      this.storyComposeOpen = false;
    };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, hide);
    } else {
      hide();
    }
    this.storyComposeUri = '';
    this.storyComposeText = '';
  }

  private async submitStory(): Promise<void> {
    if (this.storyPublishing || this.storyComposeUri === '') {
      return;
    }
    this.blurInput();
    const epoch = this.sessionEpoch;
    const caption = this.storyComposeText;
    this.storyPublishing = true;
    try {
      const key: string = await JikeApi.get().uploadStoryImage(this.storyComposeUri);
      if (epoch !== this.sessionEpoch) { return; }
      await JikeApi.get().createStory(key, caption);
      if (epoch !== this.sessionEpoch) { return; }
      this.storyPublishing = false;
      const hide = (): void => {
        this.storyComposeOpen = false;
      };
      if (this.animEnabled) {
        this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, hide);
      } else {
        hide();
      }
      this.storyComposeUri = '';
      this.storyComposeText = '';
      this.toast('状态已发布');
      this.storiesLoaded = false;
      this.loadStories(true);
    } catch (err) {
      const e: Error = err as Error;
      if (epoch !== this.sessionEpoch) { return; }
      this.storyPublishing = false;
      this.toast('发布状态失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
  }

  private syncFeedPost(post: PostUi): void {
    const feedIndex = this.feed.findIndex((p: PostUi) => p.id === post.id);
    if (feedIndex >= 0) {
      this.feed[feedIndex] = post;
      this.feedSource.changeItem(feedIndex, post);
    }
    const myPostsIndex = this.myPosts.findIndex((p: PostUi) => p.id === post.id);
    if (myPostsIndex >= 0) {
      this.myPosts[myPostsIndex] = post;
      this.myPostsSource.changeItem(myPostsIndex, post);
    }
    const searchPostsIndex = this.searchPosts.findIndex((p: PostUi) => p.id === post.id);
    if (searchPostsIndex >= 0) {
      this.searchPosts[searchPostsIndex] = post;
    }
    const discoverPostsIndex = this.discoverPosts.findIndex((p: PostUi) => p.id === post.id);
    if (discoverPostsIndex >= 0) {
      this.discoverPosts[discoverPostsIndex] = post;
      this.discoverSource.changeItem(discoverPostsIndex, post);
    }
    const topicPostsIndex = this.topicPosts.findIndex((p: PostUi) => p.id === post.id);
    if (topicPostsIndex >= 0) {
      this.topicPosts[topicPostsIndex] = post;
    }
    const userPostsIndex = this.userPosts.findIndex((p: PostUi) => p.id === post.id);
    if (userPostsIndex >= 0) {
      this.userPosts[userPostsIndex] = post;
      this.userPostsSource.changeItem(userPostsIndex, post);
    }
    if (this.detail.id === post.id) {
      this.detail = post;
    }
  }

  /* ------------------------------ 动态详情 ------------------------------ */

  private openDetail(item: PostUi, scope: string = 'feed', toComments: boolean = false): void {
    if (item.id === '') {
      return;
    }
    this.blurInput();
    this.rememberLayer('detail');
    this.detailSourceScope = scope;
    this.detailFromComment = toComments && scope !== 'notice';

    this.detailReqSeq = this.detailReqSeq + 1;
    this.commentImage = '';
    this.detailUnavailable = false;
    this.jumpRequested = toComments;
    this.commentAnchor = 0;
    this.detail = item;
    this.detailExists = true;
    this.detailPostId = item.id;
    this.detailOrder = 'LIKES';
    this.sortingComments = false;
    this.detailComments = [];
    this.commentCursor = null;
    this.detailHasMoreComments = false;
    this.detailLoading = true;
    this.detailCommentsError = false;
    this.commentMoreLoading = false;
    this.commentDraft = '';
    this.commentSending = false;
    this.replyTargetId = '';
    this.replyTargetName = '';
    this.commentLikeBusyIds.clear();
    const h: number | undefined = this.postCardHeights.get(scope + '_' + item.id);
    this.detailSourceHeight = h !== undefined ? h : 0;
    const showDetail = (): void => {

      this.pushStack('detail');
    };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: this.detailFromComment ? 330 : 210, curve: Curve.FastOutSlowIn }, showDetail);
    } else {
      showDetail();
    }
    this.loadDetail(this.detailReqSeq);
  }

  private openOriginal(source: PostUi): void {
    const id = source.targetId;
    if (!id || id === source.id) { return; }
    const known = this.findPostById(id);
    const original = known ? copyPost(known) : emptyPostUi();
    original.id = id;
    if (!original.authorUsername || !source.targetAuthorUsername ||
      original.authorUsername === source.targetAuthorUsername) {
      original.authorUsername = original.authorUsername || source.targetAuthorUsername || '';
      original.authorName = original.authorName || source.targetAuthorName;
      original.avatarUrl = original.avatarUrl || source.targetAvatarUrl || '';
    }
    if (!known) {
      original.content = source.targetContent;
      original.mentions = source.targetMentions;
      original.topicId = source.targetTopicId || '';
      original.topicName = source.targetTopicName || '';
      original.imageUrls = source.targetImageUrls.slice();
      original.linkTitle = source.targetLinkTitle || '';
      original.linkUrl = source.targetLinkUrl || '';
    }
    this.openDetail(original, 'original');
  }

  private async fillAuthorAvatar(seq: number, id: string, username: string): Promise<void> {
    if (!username) { return; }
    try {
      const user = await JikeApi.get().getProfile(username);
      if (seq !== this.detailReqSeq || this.detail.id !== id || this.detail.authorUsername !== username ||
        this.detail.avatarUrl || !user.avatarUrl || (user.username !== username && user.id !== username)) { return; }
      const updated = copyPost(this.detail);
      updated.avatarUrl = user.avatarUrl;
      if (!updated.authorName || updated.authorName === '即友') { updated.authorName = user.screenName; }
      this.detail = updated;
    } catch (_) {}
  }

  // 从通知等只有动态 id 的入口进入详情
  private openDetailById(id: string, toComments: boolean = false): void {
    if (id === '') {
      this.toast('该通知没有可跳转的原动态');
      return;
    }
    const known: PostUi | null = this.findPostById(id);
    if (known !== null) {
      this.openDetail(known, 'notice', toComments);
      return;
    }
    const stub: PostUi = emptyPostUi();
    stub.id = id;
    this.openDetail(stub, 'notice', toComments);
  }

  private async loadDetail(seq: number, keepComments: boolean = false): Promise<void> {
    const id = this.detailPostId;
    // 转发和原帖不能共用原帖详情接口。
    const comments = keepComments ? Promise.resolve() : this.reloadComments();
    if (this.detail.type !== 'REPOST') {
      try {
        const fresh = await JikeApi.get().getPostDetail(id);
        if (seq !== this.detailReqSeq) { return; }
        if (fresh.id !== id) { throw new Error('动态不可用'); }
        this.detailUnavailable = false;
        const previous = this.detail;
        if (!fresh.authorUsername || !previous.authorUsername || fresh.authorUsername === previous.authorUsername) {
          fresh.authorUsername = fresh.authorUsername || previous.authorUsername;
          fresh.avatarUrl = fresh.avatarUrl || previous.avatarUrl;
          if (!fresh.authorName || fresh.authorName === '即友' || fresh.authorName === fresh.authorUsername) {
            fresh.authorName = previous.authorName || fresh.authorName;
          }
        }
        if (fresh.content === previous.content && !fresh.mentions?.length) {
          fresh.mentions = previous.mentions;
        }
        if (fresh.targetId === previous.targetId && fresh.targetContent === previous.targetContent &&
          !fresh.targetMentions?.length) {
          fresh.targetMentions = previous.targetMentions;
        }
        this.detail = fresh;
        this.syncFeedPost(fresh);
      } catch (err) {
        if (seq === this.detailReqSeq) { this.detailUnavailable = true; }
      }
    }
    if (seq === this.detailReqSeq && this.detailSourceScope === 'original' && !this.detail.avatarUrl) {
      this.fillAuthorAvatar(seq, id, this.detail.authorUsername);
    }
    await comments;
    if (seq !== this.detailReqSeq) { return; }
    this.detailLoading = false;
    this.jumpToComments();
  }

  private jumpToComments(): void {
    if (!this.jumpRequested || this.detailLoading) { return; }
    const seq = this.detailReqSeq;
    this.getUIContext().postFrameCallback(new NextFrame(() => {
      if (!this.jumpRequested || seq !== this.detailReqSeq || this.commentAnchor <= 0 || this.screen !== 'detail') { return; }
      this.jumpRequested = false;
      this.detailScroller.scrollTo({ xOffset: 0, yOffset: this.commentAnchor,
        animation: this.animEnabled ? { duration: 200, curve: Curve.FastOutSlowIn } : false });
    }));
  }

  private commentType(): string {
    return this.detail.type === 'REPOST' ? 'REPOST' : 'ORIGINAL_POST';
  }

  private async pickCommentImage(): Promise<void> {
    if (this.commentSending) { return; }
    const seq = this.detailReqSeq;
    try {
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const result = await new photoAccessHelper.PhotoViewPicker().select(options);
      if (seq === this.detailReqSeq && result.photoUris.length > 0 && !this.commentSending) {
        this.commentImage = result.photoUris[0];
        this.toast('点缩略图可移除图片');
      }
    } catch (e) {
      if (seq === this.detailReqSeq) { this.toast('未能选择图片'); }
    }
  }

  // 仅排列一级评论，回复始终跟随原评论。无有效时间的记录排在同组末尾。
  private sortedComments(rows: CommentUi[], order: string): CommentUi[] {
    return rows.slice().sort((a: CommentUi, b: CommentUi) => {
      const time = b.createdMillis - a.createdMillis;
      const likes = b.likeCount - a.likeCount;
      return order === 'TIME' ? (time || likes) : (likes || time);
    });
  }

  private selectCommentOrder(order: string, story: boolean): void {
    if (order !== 'TIME' && order !== 'LIKES') { return; }
    if (story) {
      if (this.storyCommentsLoading || this.storyOrder === order) { return; }
      if (this.storyCommentsHasMore) { this.loadActiveStoryComments(false, order); }
      else { this.storyOrder = order; }
      return;
    }
    if (this.sortingComments || this.detailLoading || this.commentSending || this.detailOrder === order) { return; }
    if (this.detailHasMoreComments) { this.reloadComments(order); }
    else { this.detailOrder = order; }
  }

  private async reloadComments(order: string = this.detailOrder): Promise<void> {
    const seq: number = this.detailReqSeq;
    const postId: string = this.detailPostId;
    const request = ++this.commentsSeq;
    this.sortingComments = order !== this.detailOrder;
    this.commentMoreLoading = false;
    try {
      const page = await JikeApi.get().getComments(postId, null, this.commentType(), order);
      if (seq !== this.detailReqSeq || request !== this.commentsSeq) {
        return;
      }
      this.detailOrder = order;
      this.detailComments = page.comments;
      this.commentCursor = page.loadMoreKey;
      this.detailHasMoreComments = page.loadMoreKey !== null;
      this.detailCommentsError = false;
    } catch (err) {
      if (seq !== this.detailReqSeq || request !== this.commentsSeq) {
        return;
      }
      if (this.sortingComments) { this.toast('排序加载失败，已保留原顺序'); }
      // 刷新评论失败时保留已有评论；首次加载失败标记为错误态，与「暂无评论」区分
      if (this.detailComments.length === 0) {
        this.detailHasMoreComments = false;
        this.commentCursor = null;
        this.detailCommentsError = true;
      }
    } finally {
      if (seq === this.detailReqSeq && request === this.commentsSeq) { this.sortingComments = false; }
    }
  }

  private async loadMoreComments(): Promise<void> {
    if (this.commentCursor === null || this.commentMoreLoading || this.sortingComments) {
      return;
    }
    const seq: number = this.detailReqSeq;
    const request = this.commentsSeq;
    const cursor = this.commentCursor;
    const postId: string = this.detailPostId;
    this.commentMoreLoading = true;
    try {
      const page = await JikeApi.get().getComments(postId, cursor, this.commentType(), this.detailOrder);
      if (seq !== this.detailReqSeq || request !== this.commentsSeq) {
        return;
      }
      const seen: Set<string> = new Set();
      for (const c of this.detailComments) {
        seen.add(c.id);
      }
      const merged: CommentUi[] = [];
      for (const c of this.detailComments) {
        merged.push(c);
      }
      for (const c of page.comments) {
        if (c.id === '' || !seen.has(c.id)) {
          if (c.id !== '') {
            seen.add(c.id);
          }
          merged.push(c);
        }
      }
      this.detailComments = merged;
      this.detailHasMoreComments = page.loadMoreKey !== null && page.comments.length > 0 &&
        JSON.stringify(page.loadMoreKey) !== JSON.stringify(cursor);
      this.commentCursor = this.detailHasMoreComments ? page.loadMoreKey : null;
    } catch (err) {
      if (seq === this.detailReqSeq && request === this.commentsSeq) {
        this.toast('加载评论失败');
      }
    }
    if (seq === this.detailReqSeq && request === this.commentsSeq) {
      this.commentMoreLoading = false;
    }
  }

  private async toggleLike(): Promise<void> {
    if (!this.detailExists) {
      return;
    }
    await this.toggleLikeItem(this.detail);
  }

  private findPostById(id: string): PostUi | null {
    if (this.detailExists && this.detail.id === id) {
      return this.detail;
    }
    for (const p of this.feed) {
      if (p.id === id) {
        return p;
      }
    }
    for (const p of this.searchPosts) {
      if (p.id === id) {
        return p;
      }
    }
    for (const p of this.myPosts) {
      if (p.id === id) {
        return p;
      }
    }
    for (const p of this.discoverPosts) {
      if (p.id === id) {
        return p;
      }
    }
    for (const p of this.topicPosts) {
      if (p.id === id) {
        return p;
      }
    }
    for (const p of this.userPosts) {
      if (p.id === id) {
        return p;
      }
    }
    return null;
  }

  // 列表卡片上直接点赞/取消点赞：乐观更新 + 单条互斥，失败只回滚点赞字段，不覆盖同时发生的评论数变化
  private async toggleLikeItem(item: PostUi): Promise<void> {
    if (item.id === '' || this.postLikeBusyIds.has(item.id)) {
      return;
    }
    const latest: PostUi | null = this.findPostById(item.id);
    const cur: PostUi = latest !== null ? latest : item;
    if (cur.type === 'REPOST') {
      this.toast('暂不支持给转发动态点赞');
      return;
    }
    const epoch = this.sessionEpoch;
    const wantLike: boolean = !cur.liked;
    this.postLikeBusyIds.add(cur.id);
    const optimistic: PostUi = copyPost(cur);
    optimistic.liked = wantLike;
    optimistic.likeCount = optimistic.likeCount + (wantLike ? 1 : -1);
    if (optimistic.likeCount < 0) {
      optimistic.likeCount = 0;
    }
    this.syncFeedPost(optimistic);
    try {
      await JikeApi.get().likePost(cur.id, wantLike);
      if (epoch !== this.sessionEpoch) { return; }
      this.toast(wantLike ? '已点赞' : '已取消点赞');
    } catch (err) {
      if (epoch !== this.sessionEpoch) { return; }
      const now: PostUi | null = this.findPostById(cur.id);
      if (now !== null) {
        const reverted: PostUi = copyPost(now);
        reverted.liked = cur.liked;
        reverted.likeCount = cur.likeCount;
        this.syncFeedPost(reverted);
      }
      const e: Error = err as Error;
      this.toast('操作失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
    this.postLikeBusyIds.delete(cur.id);
  }

  private applyCommentLikeById(commentId: string, liked: boolean): void {
    const arr: CommentUi[] = [];
    for (const cur of this.detailComments) {
      if (cur.id !== commentId) {
        arr.push(cur);
        continue;
      }
      const delta: number = liked === cur.liked ? 0 : (liked ? 1 : -1);
      let nextCount: number = cur.likeCount + delta;
      if (nextCount < 0) {
        nextCount = 0;
      }
      arr.push({
        id: cur.id,
        imageUrls: cur.imageUrls,
        replies: cur.replies,
        mentions: cur.mentions, linkUrl: cur.linkUrl, linkTitle: cur.linkTitle,
        createdMillis: cur.createdMillis,
        content: cur.content,
        timeText: cur.timeText,
        authorName: cur.authorName,
        authorUsername: cur.authorUsername,
        authorAvatar: cur.authorAvatar,
        likeCount: nextCount,
        liked: liked
      });
    }
    this.detailComments = arr;
  }

  private async toggleCommentLike(commentId: string): Promise<void> {
    if (commentId === '' || this.commentLikeBusyIds.has(commentId)) {
      return;
    }
    let cur: CommentUi | null = null;
    for (const c of this.detailComments) {
      if (c.id === commentId) {
        cur = c;
        break;
      }
    }
    if (cur === null) {
      return;
    }
    const seq = this.detailReqSeq;
    const target: boolean = !cur.liked;
    this.commentLikeBusyIds.add(commentId);
    this.applyCommentLikeById(commentId, target);
    try {
      await JikeApi.get().likeComment(commentId, target, this.commentType());
    } catch (err) {
      if (seq !== this.detailReqSeq) { return; }
      this.applyCommentLikeById(commentId, !target);
      const e: Error = err as Error;
      this.toast('评论点赞失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
    if (seq !== this.detailReqSeq) { return; }
    this.commentLikeBusyIds.delete(commentId);
  }
  private replyTo(comment: CommentUi): void {
    if (comment.id === '' || this.commentSending) { return; }
    this.replyTargetId = comment.id;
    this.replyTargetName = comment.authorName || '即友';
    try {
      this.getUIContext().getFocusController().requestFocus('comment-editor');
    } catch (_) {
      // 键盘尚未挂载时，保留回复目标，仍可手动点输入框。
    }
  }
  private async submitComment(): Promise<void> {
    const content: string = this.commentDraft.trim();
    const image = this.commentImage;
    if (content === '' && image === '') {
      this.toast('请添加文字或图片');
      return;
    }
    if (this.commentSending) {
      return;
    }
    const postId = this.detailPostId;
    const seq = this.detailReqSeq;
    const reply = this.replyTargetId;
    const draft = this.commentDraft;
    this.blurInput();
    this.commentSending = true;
    try {
      const keys: string[] = [];
      if (image !== '') {
        const key = await JikeApi.get().uploadImage(image);
        if (seq !== this.detailReqSeq || postId !== this.detailPostId) { return; }
        if (!key) { throw new Error('图片上传失败'); }
        keys.push(key);
      }
      await JikeApi.get().addComment(postId, content, reply, keys, this.commentType());
      if (seq !== this.detailReqSeq || postId !== this.detailPostId) { return; }
      if (image === this.commentImage && draft === this.commentDraft && reply === this.replyTargetId) {
        this.commentImage = '';
        this.commentDraft = '';
        this.replyTargetId = '';
        this.replyTargetName = '';
      }

      this.toast('评论已发布');
      if (this.detailExists) {
        const updated: PostUi = copyPost(this.detail);
        updated.commentCount = updated.commentCount + 1;
        this.detail = updated;
        this.syncFeedPost(updated);
      }
      await this.reloadComments();
    } catch (err) {
      if (seq !== this.detailReqSeq || postId !== this.detailPostId) { return; }
      const e: Error = err as Error;
      this.toast('评论失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
    if (seq === this.detailReqSeq) { this.commentSending = false; }
  }

  /* ------------------------------ 搜索 ------------------------------ */

  private async doSearch(): Promise<void> {
    const kw: string = this.keyword.trim();
    if (kw === '') {
      this.toast('请输入搜索关键词');
      return;
    }
    this.blurInput();
    const url = /^https:\/\/web\.okjike\.com\/(originalPost|user|topic|repost)\/([a-z0-9_-]+)\/?(?:[?#].*)?$/i.exec(kw);
    if (url) {
      this.searchSeq++;
      this.searching = false;
      this.searchingTopics = false;
      const kind = url[1].toLowerCase();
      if (kind === 'originalpost') { this.openDetailById(url[2]); }
      else if (kind === 'user') { this.openUser(url[2], '用户主页'); }
      else if (kind === 'topic') { this.openTopic(url[2], '圈子'); }
      else { this.viewRepost(url[2]); }
      return;
    }
    // 以最后一次输入为准：之前的请求即使晚返回也不会覆盖最新结果
    this.searchSeq = this.searchSeq + 1;
    const seq: number = this.searchSeq;
    this.searching = true;
    this.searchingTopics = false;
    this.topicLookupFailed = false;
    this.searchError = '';
    this.searchDone = false;
    this.searchPosts = [];
    this.searchUsers = [];
    this.searchTopics = [];
    try {
      const result = await JikeApi.get().search(kw);
      if (seq !== this.searchSeq) {
        return;
      }
      if (kw.length <= 72) {
        this.saveSearches([kw].concat(this.recentSearches.filter((v: string) => v !== kw)).slice(0, 8));
      }
      this.searchPosts = result.posts;
      this.searchUsers = result.users;
      this.searchTopics = result.topics;
      this.searchDone = true;
      if (result.topics.length === 0) {
        this.supplementSearchTopics(kw, seq);
      }
    } catch (err) {
      if (seq !== this.searchSeq) {
        return;
      }
      const e: Error = err as Error;
      this.searchError = e.message !== undefined ? e.message : '搜索失败';
    }
    if (seq === this.searchSeq) {
      this.searching = false;
    }
  }

  // 综合结果有时只返回动态。异步补查圈子，不延迟动态和用户的展示。
  private async supplementSearchTopics(keyword: string, seq: number): Promise<void> {
    this.searchingTopics = true;
    try {
      const topics = await JikeApi.get().searchTopics(keyword);
      if (seq === this.searchSeq) { this.searchTopics = topics; }
    } catch (err) {
      if (seq === this.searchSeq) { this.topicLookupFailed = true; }
    } finally {
      if (seq === this.searchSeq) { this.searchingTopics = false; }
    }
  }
  /* ------------------------------ 发现（动态广场） ------------------------------ */

  private shufflePosts(input: PostUi[]): PostUi[] {
    const arr: PostUi[] = input.slice();
    for (let i = arr.length - 1; i > 0; i--) {
      const j: number = Math.floor(Math.random() * (i + 1));
      const tmp: PostUi = arr[i];
      arr[i] = arr[j];
      arr[j] = tmp;
    }
    return arr;
  }

  private shuffleTopics(input: TopicUi[]): TopicUi[] {
    const arr: TopicUi[] = input.slice();
    for (let i = arr.length - 1; i > 0; i--) {
      const j: number = Math.floor(Math.random() * (i + 1));
      const tmp: TopicUi = arr[i];
      arr[i] = arr[j];
      arr[j] = tmp;
    }
    return arr;
  }

  // 用本账号已加载的发帖频次排序。同频时，最近成功发布的圈子优先。
  private recommendedTopics(): TopicUi[] {
    const counts = new Map<string, number>();
    const unique = new Set<string>();
    for (const post of this.myPosts) {
      if (!post.topicId || !post.topicName || (post.id && unique.has(post.id))) { continue; }
      if (post.id) { unique.add(post.id); }
      counts.set(post.topicId, (counts.get(post.topicId) ?? 0) + 1);
    }
    const preferred = this.personalTopics();
    preferred.sort((a: TopicUi, b: TopicUi) => (counts.get(b.id) ?? 1) - (counts.get(a.id) ?? 1));
    const result: TopicUi[] = [];
    const seen = new Set<string>();
    for (const topic of preferred.concat(this.discoverTopics)) {
      if (!topic.id || !topic.content || seen.has(topic.id)) { continue; }
      result.push(topic);
      seen.add(topic.id);
      if (result.length === 12) { break; }
    }
    return result;
  }

  private extractDiscoverTopics(posts: PostUi[]): TopicUi[] {
    const seen: Set<string> = new Set();
    const list: TopicUi[] = [];
    for (const p of posts) {
      if (p.topicId !== '' && p.topicName !== '' && !seen.has(p.topicId)) {
        seen.add(p.topicId);
        list.push({
          id: p.topicId,
          content: p.topicName,
          briefIntro: '',
          followersCount: 0,
          postsCount: 0
        });
      }
    }
    return this.shuffleTopics(list).slice(0, 12);
  }

  // 动态广场推荐流：内容来自不同圈子/板块，客户端再随机洗牌，突出「随机板块的随机内容」
  private async loadDiscover(reset: boolean): Promise<void> {
    if (this.offline) { return; }
    if (reset) {
      if (this.discoverLoading) {
        return;
      }
      this.discoverSeq = this.discoverSeq + 1;
      this.discoverLoading = true;
      this.discoverLoadingMore = false;
      this.discoverError = '';
      try {
        this.discoverScroller.scrollToIndex(0, false);
      } catch (err) {
      }
    } else {
      if (this.discoverLoading || this.discoverLoadingMore || !this.discoverHasMore) {
        return;
      }
      this.discoverLoadingMore = true;
    }
    const seq: number = this.discoverSeq;
    try {
      const page: FeedPage = await JikeApi.get().getRecommendFeed(30, reset ? null : this.discoverCursor);
      if (seq !== this.discoverSeq) {
        return;
      }
      const fresh: PostUi[] = [];
      const pageIds = new Set<string>();
      for (const raw of page.posts) {
        const ui: PostUi = toPostUi(raw);
        if (ui.id !== '' && !pageIds.has(ui.id)) {
          pageIds.add(ui.id);
          fresh.push(ui);
        }
      }
      const shuffled: PostUi[] = this.shufflePosts(fresh);
      if (reset) {
        this.discoverPosts = shuffled;
      } else {
        const seen: Set<string> = new Set();
        const merged: PostUi[] = [];
        for (const p of this.discoverPosts) {
          seen.add(p.id);
          merged.push(p);
        }
        for (const p of shuffled) {
          if (!seen.has(p.id)) {
            seen.add(p.id);
            merged.push(p);
          }
        }
        this.discoverPosts = merged;
      }
      this.discoverSource.setItems(this.discoverPosts.slice());
      if (reset || this.discoverTopics.length === 0) {
        this.discoverTopics = this.extractDiscoverTopics(this.discoverPosts);
      }
      this.discoverCursor = page.loadMoreKey;
      this.discoverHasMore = this.hasNextPage(this.discoverCursors, reset, page.loadMoreKey, page.posts.length);
      this.discoverLoaded = true;
    } catch (err) {
      if (seq !== this.discoverSeq) {
        return;
      }
      const e: Error = err as Error;
      const msg: string = e.message !== undefined ? e.message : '加载失败';
      if (this.discoverPosts.length === 0) {
        this.discoverError = msg;
      } else {
        this.toast('发现加载失败：' + msg);
      }
    }
    if (seq === this.discoverSeq) {
      this.discoverLoading = false;
      this.discoverLoadingMore = false;
    }
  }

  // 发现页下拉刷新：换成一批新的推荐内容，并保证官方 Refresh 指示器至少停留一小段时间
  private async refreshDiscover(): Promise<void> {
    if (this.discoverRefreshing) { return; }
    this.discoverRefreshing = true;
    const epoch = this.sessionEpoch;
    const started = Date.now();
    try {
      await this.loadDiscover(true);
    } finally {
      setTimeout(() => {
        if (epoch === this.sessionEpoch) { this.discoverRefreshing = false; }
      }, Math.max(0, 520 - (Date.now() - started)));
    }
  }

  /* ------------------------------ 话题页 ------------------------------ */

  private async readTopicInfo(id: string, title: string): Promise<void> {
    const seq = this.topicReqSeq;
    const epoch = this.sessionEpoch;
    try {
      const info = await JikeApi.get().topicProfile(id, title);
      if (!info || info.id !== this.topicId || seq !== this.topicReqSeq || epoch !== this.sessionEpoch) { return; }
      this.topicInfo = info;
      if (info.content) { this.topicName = info.content; }
    } catch (_) {}
  }

  private openTopic(topicId: string, topicName: string): void {
    if (topicId === '') {
      return;
    }
    this.rememberLayer('topic');
    this.topicReqSeq = this.topicReqSeq + 1;
    this.topicId = topicId;
    this.topicName = topicName;
    this.topicInfo = this.discoverTopics.find((t: TopicUi) => t.id === topicId) ??
      this.searchTopics.find((t: TopicUi) => t.id === topicId) ?? null;
    this.topicExpanded = false;
    this.readTopicInfo(topicId, topicName);
    this.topicPosts = [];
    this.topicCursor = null;
    this.topicHasMore = true;
    this.topicError = '';
    this.topicLoading = false;
    this.topicLoadingMore = false;
    this.pushStack('topic');
    try {
      this.topicScroller.scrollToIndex(0, false);
    } catch (err) {
    }
    this.loadTopic(true);
  }

  // 话题/圈子的最新动态：复用 /1.0/topics/tabs/square/feed，按 lastId 分页，可看完该话题全部最新动态
  private async loadTopic(reset: boolean): Promise<void> {
    if (this.topicLoading || this.topicLoadingMore || (!reset && !this.topicHasMore)) {
      return;
    }
    if (reset) {
      this.topicLoading = true;
      this.topicLoadingMore = false;
      this.topicError = '';
    } else {
      this.topicLoadingMore = true;
    }
    const seq: number = this.topicReqSeq;
    const tid: string = this.topicId;
    try {
      const page: FeedPage = await JikeApi.get().getTopicFeed(tid, 20, reset ? null : this.topicCursor);
      if (seq !== this.topicReqSeq) {
        return;
      }
      const seen: Set<string> = new Set();
      const merged: PostUi[] = reset ? [] : this.topicPosts.slice();
      if (!reset) {
        for (const p of this.topicPosts) {
          seen.add(p.id);
        }
      }
      for (const raw of page.posts) {
        const ui: PostUi = toPostUi(raw);
        if (ui.id !== '' && !seen.has(ui.id)) {
          seen.add(ui.id);
          merged.push(ui);
        }
      }
      this.topicPosts = merged;
      this.topicCursor = page.loadMoreKey;
      this.topicHasMore = this.hasNextPage(this.topicCursors, reset, page.loadMoreKey, page.posts.length);
    } catch (err) {
      if (seq !== this.topicReqSeq) {
        return;
      }
      const e: Error = err as Error;
      const msg: string = e.message !== undefined ? e.message : '加载失败';
      if (this.topicPosts.length === 0) {
        this.topicError = msg;
      } else {
        this.toast('话题动态加载失败：' + msg);
      }
    }
    if (seq === this.topicReqSeq) {
      this.topicLoading = false;
      this.topicLoadingMore = false;
    }
  }

  /* ------------------------------ 通知 ------------------------------ */

  private filteredNotices(): NoticeUi[] {
    if (this.noticeCategory === 'all') { return this.notices; }
    const list: NoticeUi[] = [];
    for (const n of this.notices) {
      if (n.kind === this.noticeCategory) {
        list.push(n);
      } else if (this.noticeCategory === 'comment' && n.kind === 'other' && n.isMention) {
        list.push(n);
      }
    }
    return list;
  }

  private switchNoticeCategory(cat: string): void {
    if (this.noticeCategory === cat) {
      return;
    }
    this.noticeCategory = cat;
    try {
      this.noticeScroller.scrollToIndex(0, false);
    } catch (err) {
    }
  }

  private async loadNotifications(reset: boolean): Promise<void> {
    if (this.offline) { return; }
    if (!reset && (!this.noticesHasMore || this.noticeCursor === null)) { return; }
    if (this.noticesLoading) {
      if (reset) {
        this.toast('正在刷新，请稍候');
      }
      return;
    }
    const epoch = this.sessionEpoch;
    this.noticesLoading = true;
    this.noticesError = '';
    try {
      const page = await JikeApi.get().getNotifications(20, reset ? null : this.noticeCursor);
      if (epoch !== this.sessionEpoch) { return; }
      const merged: NoticeUi[] = reset ? [] : this.notices.slice();
      const seen = new Set<string>(merged.map((n: NoticeUi) => n.id));
      for (const item of page.items) {
        if (!item.id || !seen.has(item.id)) {
          seen.add(item.id);
          merged.push(item);
        }
      }
      this.notices = merged;
      this.noticeCursor = page.loadMoreKey;
      this.noticesHasMore = this.hasNextPage(this.noticeCursors, reset, page.loadMoreKey, page.items.length);
      this.refreshUnread();
    } catch (err) {
      if (epoch !== this.sessionEpoch) { return; }
      const e: Error = err as Error;
      const msg: string = e.message !== undefined ? e.message : '通知加载失败';
      if (reset && this.notices.length === 0) {
        this.noticesError = msg;
      } else {
        this.toast((reset ? '刷新通知失败：' : '加载通知失败：') + msg);
      }
    }
    this.noticesLoading = false;
  }

  // 通知页下拉刷新
  private async refreshNotices(): Promise<void> {
    if (this.noticesRefreshing) { return; }
    this.noticesRefreshing = true;
    const epoch = this.sessionEpoch;
    const started = Date.now();
    try {
      await this.loadNotifications(true);
    } finally {
      setTimeout(() => {
        if (epoch === this.sessionEpoch) { this.noticesRefreshing = false; }
      }, Math.max(0, 520 - (Date.now() - started)));
    }
  }

  private async refreshUnread(): Promise<void> {
    const epoch = this.sessionEpoch;
    try {
      const count = await JikeApi.get().getUnreadCount();
      if (epoch === this.sessionEpoch) { this.unreadCount = count; }
    } catch (err) {
      // 网络异常时保留上次成功读取的角标。
    }
  }

  /* ------------------------------ 我的 ------------------------------ */

  private postCountText(total: number, loaded: number, more: boolean, pending: boolean): string {
    if (!more && !pending) { return String(loaded); }
    if (total > loaded) { return String(total); }
    // 不展示 “20+” 这类约数：后台自动续页统计完成前先用省略号占位，完成后直接显示完整数量
    return '…';
  }

  private postCountHint(total: number, loaded: number, more: boolean, pending: boolean): string {
    const count = this.postCountText(total, loaded, more, pending);
    if (count === '…') { return ''; }
    return '共 ' + count + ' 条';
  }
  private routeChanged(): void {
    this.resetBar();
    this.cancelPaging();
    this.schedulePaging();
  }

  private cancelPaging(): void {
    if (this.pagingTimer !== -1) { clearTimeout(this.pagingTimer); }
    this.pagingTimer = -1;
  }

  private canPage(mine: boolean): boolean {
    if (this.offline || !this.pageActive) { return false; }
    if (mine) {
      return this.screen === 'main' && this.activeTab === 3 && this.meSection !== 2 && this.myPostsHasMore &&
        !this.myPostsFailed && !this.myPostsLoading && !this.myPostsLoadingMore;
    }
    return this.screen === 'user' && this.userPostsHasMore && !this.userPostsFailed && !this.userPostsLoading;
  }

  // 可见主页串行读取。滑动期间给渲染让路，临近末尾仍可直接续页。
  private schedulePaging(): void {
    const mine = this.screen === 'main';
    if (this.pagingTimer !== -1 || !this.canPage(mine)) { return; }
    this.pagingTimer = setTimeout(() => {
      this.pagingTimer = -1;
      if (!this.canPage(mine)) { return; }
      if (this.barMoving) { this.schedulePaging(); return; }
      if (mine) { this.loadMoreMyPosts(); }
      else { this.loadUserPosts(this.userProfile.username, false); }
    }, 60);
  }

  private trackCursor(keys: Set<string>, cursor: Object | null, page: ProfileBatch): void {
    if (cursor === null) { keys.clear(); }
    else { keys.add(JSON.stringify(cursor)); }
    if (page.next !== null && keys.has(JSON.stringify(page.next))) { page.stalled = true; }
  }
  private async refreshProfile(waitForPosts: boolean = false): Promise<void> {
    if (this.offline) { return; }
    const seq = ++this.profileSeq;
    this.profileError = false;
    try {
      const profile = await JikeApi.get().getProfile('');
      if (seq !== this.profileSeq) { return; }
      this.profile = profile;
      this.profileLoaded = true;
      this.profilePostTotal = profile.postCount;
      const key = profile.id !== '' ? profile.id : profile.username;
      if (key === '') { return; }
      if (this.accountKey !== key || this.preferencesReady === null) {
        this.accountKey = key;
        this.preferencesReady = this.initComposeState(key, this.sessionEpoch);
      }
      if (this.preferencesReady !== null) { await this.preferencesReady; }
      if (seq !== this.profileSeq) { return; }
      this.recordProfileVisitor();
      const myName = profile.username !== '' ? profile.username : profile.id;
      if (!this.myPostsLoaded || this.activeTab === 3) {
        const loading = this.loadMyPosts(myName, true);
        if (waitForPosts) { await loading; }
      }
    } catch (err) {
      if (seq !== this.profileSeq) { return; }
      this.profileError = true;
      const e: Error = err as Error;
      this.profileLoaded = this.myUsername() !== '';
      if (e.message !== undefined && (e.message.indexOf('401') >= 0 || e.message.indexOf('登录已失效') >= 0)) {
        this.toast(e.message.indexOf('登录已失效') >= 0 ? e.message : '登录已失效，请到「我 → 设置」退出登录后重新登录');
      }
    }
  }

  // 「我」页下拉刷新：资料与动态一起更新
  private async refreshMe(): Promise<void> {
    if (this.meRefreshing) { return; }
    this.meRefreshing = true;
    const epoch = this.sessionEpoch;
    const started = Date.now();
    try {
      await this.refreshProfile(true);
    } finally {
      setTimeout(() => {
        if (epoch === this.sessionEpoch) { this.meRefreshing = false; }
      }, Math.max(0, 520 - (Date.now() - started)));
    }
  }

  private async loadVisitorHistory(): Promise<void> {
    if (this.visitorHistoryLoaded || this.composePrefs === null) {
      return;
    }
    const epoch = this.sessionEpoch;
    this.visitorHistoryLoaded = true;
    try {
      const val: preferences.ValueType = await this.composePrefs.get('visitor_history', '');
      if (epoch !== this.sessionEpoch) { return; }
      if (typeof val === 'string' && val !== '') {
        const arr: VisitorRecordUi[] = JSON.parse(val) as VisitorRecordUi[];
        if (Array.isArray(arr)) {
          const fixed: VisitorRecordUi[] = [];
          for (const r of arr) {
            if (r !== null && r !== undefined && (r.id !== '' || r.username !== '')) {
              fixed.push(r);
            }
          }
          if (this.visitorHistory.length === 0) {
            this.visitorHistory = fixed;
          }
        }
      }
    } catch (err) {
      // 忽略访客历史缓存读取失败
    }
  }

  private async recordProfileVisitor(): Promise<void> {
    const epoch = this.sessionEpoch;
    await this.loadVisitorHistory();
    if (epoch !== this.sessionEpoch) { return; }
    const vi = this.profile.visitInfo;
    if (vi === null || vi === undefined || vi.latestVisitor === null) {
      return;
    }
    const u: UserUi = vi.latestVisitor;
    if (u.id === '' && u.username === '') {
      return;
    }
    // 同一位最近访客连续出现，不能据此推断发生了新访问。
    const latest = this.visitorHistory[0];
    if (latest && ((u.id !== '' && u.id === latest.id) ||
      (u.username !== '' && u.username === latest.username))) { return; }
    const rec: VisitorRecordUi = {
      id: u.id,
      username: u.username,
      screenName: u.screenName,
      avatarUrl: u.avatarUrl,
      bio: u.bio,
      recordedAt: Date.now()
    };
    const next: VisitorRecordUi[] = [rec];
    for (const old of this.visitorHistory) {
      if (rec.id !== '' && old.id === rec.id) {
        continue;
      }
      if (rec.username !== '' && old.username === rec.username) {
        continue;
      }
      next.push(old);
      if (next.length >= 30) {
        break;
      }
    }
    this.visitorHistory = next;
    const store = this.composePrefs;
    if (store !== null) {
      try {
        await store.put('visitor_history', JSON.stringify(next));
        await store.flush();
      } catch (err) {
      }
    }
  }

  private visitorTodayCount(): number {
    if (this.profile.visitInfo === null) {
      return 0;
    }
    return this.profile.visitInfo.todayCount;
  }

  private visitorLatest(): UserUi | null {
    if (this.profile.visitInfo === null) {
      return null;
    }
    return this.profile.visitInfo.latestVisitor;
  }

  private visitorLatestAvatar(): string {
    const u: UserUi | null = this.visitorLatest();
    return u !== null ? u.avatarUrl : '';
  }

  private visitorLatestName(): string {
    const u: UserUi | null = this.visitorLatest();
    if (u === null) {
      return '即友';
    }
    return u.screenName !== '' ? u.screenName : '即友';
  }

  private visitorLatestBio(): string {
    const u: UserUi | null = this.visitorLatest();
    return u !== null ? u.bio : '';
  }

  private visitorLatestUsername(): string {
    const u: UserUi | null = this.visitorLatest();
    return u !== null ? u.username : '';
  }

  private visitSummaryText(): string {
    const count: number = this.visitorTodayCount();
    const latest: UserUi | null = this.visitorLatest();
    if (latest !== null) {
      return '今日 ' + String(count) + ' 位访客 · 最近 ' + (latest.screenName !== '' ? latest.screenName : '即友');
    }
    if (this.profile.visitInfo === null && this.visitorHistory.length > 0) {
      return '查看最近访客记录';
    }
    return count > 0 ? ('今日 ' + String(count) + ' 位访客') : '今日暂无访客';
  }

  private visitorTimeText(ts: number): string {
    const d: Date = new Date(ts);
    const now: Date = new Date();
    const hh: string = (d.getHours() < 10 ? '0' : '') + String(d.getHours());
    const mm: string = (d.getMinutes() < 10 ? '0' : '') + String(d.getMinutes());
    if (d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate()) {
      return '今天 ' + hh + ':' + mm;
    }
    return String(d.getMonth() + 1) + '月' + String(d.getDate()) + '日 ' + hh + ':' + mm;
  }

  private openVisitors(): void {
    this.blurInput();
    this.visitorError = '';
    this.visitorReqSeq = this.visitorReqSeq + 1;
    const seq: number = this.visitorReqSeq;
    this.pushStack('visitors');
    this.loadVisitors(seq);
  }

  private async loadVisitors(seq: number): Promise<void> {

    this.visitorLoading = true;
    this.visitorError = '';
    try {
      if (this.preferencesReady !== null) { await this.preferencesReady; }
      if (seq !== this.visitorReqSeq) { return; }
      await this.loadVisitorHistory();
      if (seq !== this.visitorReqSeq) { return; }
      const p: UserUi = await JikeApi.get().getProfile('');
      if (seq !== this.visitorReqSeq) { return; }
      this.profile = p;
      this.profileLoaded = true;
      await this.recordProfileVisitor();
      if (seq !== this.visitorReqSeq) { return; }
      this.visitorLoaded = true;
    } catch (err) {
      const e: Error = err as Error;
      if (seq === this.visitorReqSeq) {
        this.visitorError = e.message !== undefined ? e.message : '访客信息加载失败';
      }
    }
    if (seq === this.visitorReqSeq) { this.visitorLoading = false; }
  }

  private closeVisitors(): void {
    if (this.screen !== 'visitors') {
      return;
    }
    this.visitorReqSeq++;
    this.visitorLoading = false;
    this.closeTopLayer('visitors');
  }

  // 请求失败时保留当前列表和游标。下一页和首屏都以动态 id 去重。
  private async profilePage(username: string, cursor: Object | null, existing: PostUi[],
    source?: PostDataSource): Promise<ProfileBatch> {
    const seen = new Set<string>();
    if (!source) { for (const item of existing) { seen.add(item.id); } }
    const added: PostUi[] = [];
    let key = cursor;
    for (let attempts = 0; attempts < 3; attempts++) {
      const page = await JikeApi.get().getUserPosts(username, key === null ? 20 : 50, key);
      for (const raw of page.posts) {
        if (!raw.id || seen.has(raw.id) || (source && source.contains(raw.id))) { continue; }
        const post = toPostUi(raw);
        if (post.id) {
          seen.add(post.id);
          added.push(post);
        }
      }
      const next = page.loadMoreKey;
      if (next === null) { return { items: added, next: null, stalled: false }; }
      if (JSON.stringify(next) === JSON.stringify(key)) {
        return { items: added, next: next, stalled: true };
      }
      key = next;
      if (added.length) { return { items: added, next: next, stalled: false }; }
    }
    return { items: added, next: key, stalled: true };
  }

  private async loadMyPosts(username: string, reset: boolean = true): Promise<void> {
    if (this.offline) { return; }
    if (!username || this.myPostsLoading || (!reset &&
      (this.myPostsLoadingMore || !this.myPostsHasMore || this.myPostsCursor === null))) { return; }
    const seq = ++this.myPostsSeq;
    this.myPostsFailed = false;
    this.myPostsLoading = reset;
    this.myPostsLoadingMore = !reset;
    if (reset) {
      if (this.composePrefs !== null && !this.myPosts.length) {
        try {
          const data = await this.composePrefs.get('my_posts_cache', '');
          if (seq !== this.myPostsSeq) { return; }
          if (typeof data === 'string' && data) {
            const cached: PostUi[] = JSON.parse(data) as PostUi[];
            if (Array.isArray(cached) && cached.length) {
              this.myPosts = cached;
              this.myPostsSource.setItems(cached);
            }
          }
        } catch (_) {
          // 缓存不可读时继续请求，不将缓存当成最后一页。
        }
      }
    }
    if (seq !== this.myPostsSeq) { return; }
    try {
      const cursor = reset ? null : this.myPostsCursor;
      const page = await this.profilePage(username, cursor, [], reset ? undefined : this.myPostsSource);
      if (seq !== this.myPostsSeq) { return; }
      this.trackCursor(this.mineKeys, cursor, page);
      const list: PostUi[] = reset ? page.items : this.myPosts.concat(page.items);
      this.myPosts = list;
      if (reset) { this.myPostsSource.setItems(list); }
      else { this.myPostsSource.append(list, page.items); }
      this.myPostsCursor = page.next;
      this.myPostsHasMore = page.next !== null;
      this.myPostsFailed = page.stalled;
      this.myPostsLoaded = true;
      if (reset) { this.persistMyPostsCache(list); }
    } catch (_) {
      if (seq === this.myPostsSeq) { this.myPostsFailed = true; }
    } finally {
      if (seq === this.myPostsSeq) {
        this.myPostsLoading = false;
        this.myPostsLoadingMore = false;
      }
    }
    if (seq === this.myPostsSeq) { this.schedulePaging(); }
  }

  private persistMyPostsCache(list: PostUi[]): void {
    if (this.composePrefs === null) {
      return;
    }
    try {
      const first: PostUi[] = list.slice(0, 20);
      const store = this.composePrefs;
      store.put('my_posts_cache', JSON.stringify(first)).then(() => store.flush()).catch(() => {

      });
    } catch (err) {
    }
  }

  private loadMoreMyPosts(): void {
    const myName: string = this.profile.username !== '' ? this.profile.username : this.profile.id;
    if (myName !== '') {
      this.loadMyPosts(myName, this.myPostsCursor === null);
    }
  }

  /* ------------------------------ 转发动态 ------------------------------ */

  private openRepost(item: PostUi): void {
    if (item.id === '') {
      return;
    }
    this.blurInput();
    this.repostTarget = item;
    this.repostText = '';
    this.repostSending = false;
    this.repostOpen = true;
  }

  private closeRepost(): void {
    this.repostOpen = false;
    this.repostSending = false;
  }

  private cancelRepost(): void {
    if (this.repostSending) {
      this.toast('正在转发，请稍候');
      return;
    }
    const hasDraft: boolean = this.repostText.trim() !== '';
    if (!hasDraft) {
      this.repostText = '';
      this.closeRepost();
      this.blurInput();
      return;
    }
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: '放弃转发？',
        message: '已输入的配文不会保留。',
        buttons: [
          { text: '继续编辑', color: this.accentInk() },
          { text: '放弃', color: '#D93025' }
        ]
      }).then((res) => {
        if (res.index === 1) {
          this.repostText = '';
          this.closeRepost();
          this.blurInput();
        }
      }).catch(() => {
      });
    } catch (err) {
      this.repostText = '';
      this.closeRepost();
      this.blurInput();
    }
  }

  private async submitRepost(): Promise<void> {
    if (this.repostSending || this.repostTarget.id === '') {
      return;
    }
    const epoch = this.sessionEpoch;
    this.repostSending = true;
    try {
      const targetType: string = this.repostTarget.type === 'REPOST' ? 'REPOST' : 'ORIGINAL_POST';
      await JikeApi.get().repostPost(this.repostTarget.id, this.repostText.trim(), targetType);
      if (epoch !== this.sessionEpoch) { return; }
      const latest: PostUi | null = this.findPostById(this.repostTarget.id);
      if (latest !== null) {
        const updated: PostUi = copyPost(latest);
        updated.repostCount = updated.repostCount + 1;
        this.syncFeedPost(updated);
      }
      this.repostText = '';
      this.closeRepost();
      this.blurInput();
      this.toast('已转发');
    } catch (err) {
      const e: Error = err as Error;
      if (epoch !== this.sessionEpoch) { return; }
      this.toast('转发失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
    this.repostSending = false;
  }

  /* ------------------------------ 发动态 ------------------------------ */

  private async submitPost(): Promise<void> {
    const content: string = this.composeText.trim();
    if (content === '' && this.composeImages.length === 0) {
      this.toast('请输入动态内容');
      return;
    }
    if (this.composeSending) {
      return;
    }
    this.blurInput();
    const epoch = this.sessionEpoch;
    const topicId = this.composeTopicId.trim();
    const topicName = this.composeTopicName;
    const images = this.composeImages.slice();
    this.composeSending = true;
    try {
      const keys: string[] = [];
      for (const uri of images) {
        const key: string = await JikeApi.get().uploadImage(uri);
        if (epoch !== this.sessionEpoch) { return; }
        keys.push(key);
      }
      await JikeApi.get().createPost(content, topicId, keys);
      if (epoch !== this.sessionEpoch) { return; }
      if (topicId && topicName) { this.rememberRecentTopic(topicId, topicName); }
      this.composeText = '';
      this.composeTopicId = '';
      this.composeTopicName = '';
      this.composeImages = [];
      this.composeTopicPickerOpen = false;
      this.clearComposeDraft();
      this.screenStack = ['main'];
      this.screen = 'main';
      this.activeTab = 0;
      this.toast('发布成功');
      this.loadFeed(true);
    } catch (err) {
      const e: Error = err as Error;
      if (epoch !== this.sessionEpoch) { return; }
      this.toast('发布失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
    this.composeSending = false;
  }

  /* ------------------------------ 草稿与圈子选择 ------------------------------ */

  // 旧缓存无法确认归属，保留原文件但不自动导入当前账号。
  private async initComposeState(key: string, epoch: number): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const store = await preferences.getPreferences(ctx, 'jike_user_' + encodeURIComponent(key));
      const draftText = await store.get('draft_text', '');
      const draftTid = await store.get('draft_topic_id', '');
      const draftTname = await store.get('draft_topic_name', '');
      const recent = await store.get('recent_topics', '');
      const history = await store.get('searches_v1', '');
      const saved = await store.get('bookmarks_v1', '');
      const fields = await store.get('profile_local_v1', []);
      const hidden = await store.get('profile_hidden_v1', []);
      if (epoch !== this.sessionEpoch || key !== this.accountKey) { return; }
      this.composePrefs = store;
      this.profileFields = Array.isArray(fields) && fields.every((v: string) => typeof v === 'string') ?
        (fields as string[]).slice(0, 4) : [];
      this.hiddenProfile = Array.isArray(hidden) && hidden.every((v: string) => typeof v === 'string') ?
        (hidden as string[]).slice(0, 10) : [];
      if (typeof history === 'string' && history) {
        try {
          const recentWords = JSON.parse(history) as string[];
          if (Array.isArray(recentWords)) {
            this.recentSearches = recentWords.filter((v: string) => typeof v === 'string' && v.length <= 72).slice(0, 8);
          }
        } catch (_) {}
      }
      if (Array.isArray(saved)) {
        const rows: PostUi[] = [];
        for (const value of saved as string[]) {
          try {
            const row = JSON.parse(value) as string[];
            if (Array.isArray(row) && (row.length === 4 || row.length === 6 ||
              (row.length >= 7 && row.length <= 10 && row[6] === 'v2') ||
              (row.length >= 8 && row.length <= 11 && row[6] === 'v3')) &&
              row.every((v: string) => typeof v === 'string') && row[0]) {
              const item = emptyPostUi();
              item.id = row[0];
              item.type = row[1];
              item.authorName = row[2];
              item.content = row[3];
              item.targetContent = row[4] || '';
              item.linkTitle = row[5] || '';
              if (row[6] === 'v3' && row[7].length <= 1024 && isWebAddress(row[7])) {
                item.avatarUrl = row[7];
              }
              if (row[6] === 'v2' || row[6] === 'v3') {
                item.savedPreviewUrls = row.slice(row[6] === 'v3' ? 8 : 7).filter((url: string) => url.length <= 1024 && isWebAddress(url));
              }
              rows.push(item);
            }
          } catch (_) {}
        }
        this.bookmarks = rows;
      }
      if (this.composeText === '' && typeof draftText === 'string') { this.composeText = draftText; }
      if (this.composeTopicId === '' && typeof draftTid === 'string' && draftTid !== '') {
        this.composeTopicId = draftTid;
        this.composeTopicName = typeof draftTname === 'string' ? draftTname : '';
      }
      if (typeof recent === 'string' && recent !== '') {
        const arr = JSON.parse(recent) as TopicUi[];
        if (Array.isArray(arr)) { this.recentTopics = arr; }
      }
      await this.loadVisitorHistory();
    } catch (err) {
      if (epoch === this.sessionEpoch && key === this.accountKey) {
        this.preferencesReady = null;
        this.toast('本机草稿和缓存暂不可用');
      }
    }
  }

  private draftWrites: Promise<boolean> = Promise.resolve(true);

  private saveComposeDraft(clear: boolean = false): Promise<boolean> {
    const store = this.composePrefs;
    if (store === null) { return Promise.resolve(false); }
    const content = clear ? '' : this.composeText;
    const topicId = clear ? '' : this.composeTopicId;
    const topicName = clear ? '' : this.composeTopicName;
    // 按触发顺序写入同一个账号的草稿，避免旧文本覆盖清空操作。
    this.draftWrites = this.draftWrites.then(async (): Promise<boolean> => {
      try {
        await store.put('draft_text', content);
        await store.put('draft_topic_id', topicId);
        await store.put('draft_topic_name', topicName);
        await store.flush();
        return true;
      } catch (err) {
        return false;
      }
    });
    return this.draftWrites;
  }

  private clearComposeDraft(): void {
    this.saveComposeDraft(true);
  }

  private rememberRecentTopic(topicId: string, topicName: string): void {
    const next: TopicUi[] = [];
    const fresh: TopicUi = { id: topicId, content: topicName, briefIntro: '', followersCount: 0, postsCount: 0 };
    next.push(fresh);
    for (const t of this.recentTopics) {
      if (t.id !== topicId && next.length < 8) {
        next.push(t);
      }
    }
    this.recentTopics = next;
    const store = this.composePrefs;
    if (store !== null) {
      store.put('recent_topics', JSON.stringify(next)).then(() => {
        return store.flush();
      }).catch(() => {});
    }
  }

  private dismissTopicPicker(): void {
    this.composeTopicSearchSeq++;
    this.composeTopicSearching = false;
    this.composeTopicPickerOpen = false;
    this.blurInput();
  }
  private openTopicPicker(): void {
    this.composeTopicSearchSeq++;
    this.blurInput();
    this.composeTopicKeyword = '';
    this.composeTopicResults = [];
    this.composeTopicSearching = false;
    if (this.animEnabled) {
      try {
        const ui = this.getUIContext();
        const rect = ui.getComponentUtils().getRectangleById(this.composeTopicName ? 'changeTopic' : 'chooseTopic');
        if (rect.size.width > 0) {
          this.pickerAnchorX = ui.px2vp(rect.windowOffset.x + rect.size.width / 2) - this.pageOriginX;
          this.pickerAnchorY = ui.px2vp(rect.windowOffset.y + rect.size.height / 2) - this.pageOriginY;
        }
      } catch (_) {}
    }
    this.composeTopicPickerOpen = true;
  }

  private async searchComposeTopics(): Promise<void> {
    const kw: string = this.composeTopicKeyword.trim();
    if (kw === '') {
      this.composeTopicSearchSeq++;
      this.composeTopicSearching = false;
      this.composeTopicResults = [];
      return;
    }
    if (this.composeTopicSearching) { return; }
    this.composeTopicSearchSeq = this.composeTopicSearchSeq + 1;
    const seq: number = this.composeTopicSearchSeq;
    this.composeTopicSearching = true;
    try {
      const list: TopicUi[] = await JikeApi.get().searchTopics(kw);
      if (seq === this.composeTopicSearchSeq) {
        this.composeTopicResults = list;
      }
    } catch (err) {
      if (seq === this.composeTopicSearchSeq) {
        this.toast('圈子搜索失败');
        this.composeTopicResults = [];
      }
    }
    if (seq === this.composeTopicSearchSeq) {
      this.composeTopicSearching = false;
    }
  }

  private selectComposeTopic(topicId: string, topicName: string): void {
    this.composeTopicId = topicId;
    this.composeTopicName = topicName;
    this.dismissTopicPicker();
    this.saveComposeDraft();
  }

  private clearComposeTopic(): void {
    this.composeTopicId = '';
    this.composeTopicName = '';
    this.dismissTopicPicker();
    this.saveComposeDraft();
  }

  private async pickComposeImages(): Promise<void> {
    if (this.composeSending || this.screen !== 'compose') { return; }
    const epoch = this.sessionEpoch;
    const remain: number = 9 - this.composeImages.length;
    if (remain <= 0) {
      this.toast('最多选择 9 张图片');
      return;
    }
    try {
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const opts: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = remain;
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(opts);
      if (epoch !== this.sessionEpoch || this.screen !== 'compose' || this.composeSending) { return; }
      if (result.photoUris.length > 0) {
        const next: string[] = this.composeImages.slice();
        for (const uri of result.photoUris) {
          if (next.length < 9 && next.indexOf(uri) < 0) {
            next.push(uri);
          }
        }
        this.composeImages = next;
      }
    } catch (err) {
      if (epoch === this.sessionEpoch && this.screen === 'compose') { this.toast('选择图片失败'); }
    }
  }

  private removeComposeImage(index: number): void {
    const next: string[] = [];
    for (let i = 0; i < this.composeImages.length; i++) {
      if (i !== index) {
        next.push(this.composeImages[i]);
      }
    }
    this.composeImages = next;
  }

  /* ------------------------------ 用户主页 ------------------------------ */

  private pushStack(name: string): void {
    this.resetBar();
    this.cancelPaging();
    this.screenStack = this.screenStack.concat([name]);
    this.screen = name;
  }

  private readOffset(scroller: Scroller): number {
    try {
      return scroller.currentOffset().yOffset;
    } catch (err) {
      return 0;
    }
  }

  private restoreOffset(scroller: Scroller, y: number): void {
    if (y <= 0) { return; }
    const session = this.sessionEpoch;
    setTimeout(() => {
      if (session !== this.sessionEpoch) { return; }
      try {
        scroller.scrollTo({ xOffset: 0, yOffset: y, animation: false });
      } catch (err) {
      }
    }, 60);
  }

  private rememberLayer(name: string): void {
    const index = this.screenStack.length - 1;
    this.resumes[index] = () => {};
    const duplicate = this.screenStack.indexOf(name) >= 0;
    if (name === 'detail') {
      this.detailKey++;
      if (!duplicate) { return; }
      const post = this.detail;
      const draft = this.commentDraft;
      const image = this.commentImage;
      const unavailable = this.detailUnavailable;
      const reply = this.replyTargetId;
      const replyName = this.replyTargetName;
      const comments = this.detailComments;
      const order = this.detailOrder;
      const cursor = this.commentCursor;
      const more = this.detailHasMoreComments;
      const scope = this.detailSourceScope;
      const fromComment = this.detailFromComment;
      const height = this.detailSourceHeight;
      const y = this.readOffset(this.detailScroller);
      this.resumes[index] = () => {
        this.detailKey++;
        this.detailReqSeq++;
        this.detail = post;
        this.detailExists = true;
        this.detailPostId = post.id;
        this.detailSourceScope = scope;
        this.detailFromComment = fromComment;
        this.detailSourceHeight = height;
        this.detailComments = comments;
        this.detailOrder = order;
        this.sortingComments = false;
        this.commentCursor = cursor;
        this.detailHasMoreComments = more;
        this.detailCommentsError = false;
        this.commentDraft = draft;
        this.commentImage = image;
        this.detailUnavailable = unavailable;
        this.jumpRequested = false;
        this.replyTargetId = reply;
        this.replyTargetName = replyName;
        this.commentLikeBusyIds.clear();
        this.commentMoreLoading = false;
        this.commentSending = false;
        this.detailLoading = comments.length === 0;
        this.loadDetail(this.detailReqSeq, comments.length > 0);
        this.restoreOffset(this.detailScroller, y);
      };
    } else if (name === 'topic') {
      this.topicKey++;
      if (!duplicate) { return; }
      const id = this.topicId;
      const title = this.topicName;
      const info = this.topicInfo;
      const expanded = this.topicExpanded;
      const posts = this.topicPosts;
      const cursor = this.topicCursor;
      const more = this.topicHasMore;
      const cursors = new Set<string>(this.topicCursors);
      const y = this.readOffset(this.topicScroller);
      this.resumes[index] = () => {
        this.topicKey++;
        this.topicReqSeq++;
        this.topicId = id;
        this.topicName = title;
        this.topicInfo = info;
        this.topicExpanded = expanded;
        if (!info) { this.readTopicInfo(id, title); }
        this.topicPosts = posts;
        this.topicCursor = cursor;
        this.topicHasMore = more;
        this.topicCursors = cursors;
        this.topicLoading = false;
        this.topicLoadingMore = false;
        this.topicError = '';
        if (posts.length === 0) { this.loadTopic(true); }
        this.restoreOffset(this.topicScroller, y);
      };
    } else if (name === 'user') {
      this.userKey++;
      if (!duplicate) { return; }
      const profile = this.userProfile;
      const posts = this.userPosts;
      const cursor = this.userPostsCursor;
      const failed = this.userPostsFailed;
      const more = this.userPostsHasMore;
      const keys = new Set<string>(this.userKeys);
      const y = this.readOffset(this.userScroller);
      this.resumes[index] = () => {
        this.userKey++;
        this.userReqSeq++;
        this.userPostsSeq++;
        this.userProfile = profile;
        this.userRefreshing = false;
        this.userKeys = keys;
        this.userPosts = posts;
        this.userPostsSource.setItems(posts);
        this.userPostsFailed = failed;
        this.userPostsCursor = cursor;
        this.userPostsHasMore = more;
        this.userLoading = false;
        this.userPostsLoading = false;
        this.userFollowBusy = false;
        this.userError = '';
        if (posts.length === 0) { this.loadUserProfile(profile.username, this.userReqSeq); }
        this.schedulePaging();
        this.restoreOffset(this.userScroller, y);
      };
    } else if (name === 'userList') {
      this.userListKey++;
      if (!duplicate) { return; }
      const kind = this.userListKind;
      const username = this.userListUsername;
      const title = this.userListTitle;
      const users = this.userListUsers;
      const cursor = this.userListCursor;
      const more = this.userListHasMore;
      const cursors = new Set<string>(this.userListCursors);
      const y = this.readOffset(this.userListScroller);
      this.resumes[index] = () => {
        this.userListKey++;
        this.userListSeq++;
        this.userListKind = kind;
        this.userListUsername = username;
        this.userListTitle = title;
        this.userListUsers = users;
        this.userListCursor = cursor;
        this.userListHasMore = more;
        this.userListCursors = cursors;
        this.userListError = '';
        this.userListLoading = false;
        this.userListLoadingMore = false;
        if (users.length === 0) { this.loadUserList(true); }
        this.restoreOffset(this.userListScroller, y);
      };
    }
  }

  private cancelAvatarMove(): void {
    this.avatarSequence++;
    this.avatarMoving = false;
    this.avatarPicture = '';
    this.avatarLabel = '';
  }

  private startAvatarMove(area: Area, url: string, name: string): void {
    const ui = this.getUIContext();
    const seq = this.avatarSequence;
    const size = this.areaNumber(area.width);
    const x = this.areaNumber(area.globalPosition.x ?? 0) - this.pageOriginX;
    const y = this.areaNumber(area.globalPosition.y ?? 0) - this.pageOriginY;
    if (!Number.isFinite(x + y + size) || size < 1 || size > 96) { return; }
    this.avatarPicture = url;
    this.avatarLabel = name;
    this.avatarScale = size / 56;
    this.avatarX = x + size / 2 - 28;
    this.avatarY = y + size / 2 - 28;
    this.avatarMoving = true;
    // 首帧回调有时先于目标 ListItem 的布局，等到有真实尺寸再开始移动。
    let retries = 4;
    const move = (): void => {
      if (seq !== this.avatarSequence) { return; }
      if (this.screen !== 'user') { this.cancelAvatarMove(); return; }
      try {
        const dest = ui.getComponentUtils().getRectangleById('userProfileAvatar');
        if (dest.size.width <= 0) {
          if (retries-- > 0) { ui.postFrameCallback(new NextFrame(move)); }
          else { this.cancelAvatarMove(); }
          return;
        }
        const left = ui.px2vp(dest.windowOffset.x) - this.pageOriginX;
        const top = ui.px2vp(dest.windowOffset.y) - this.pageOriginY;
        ui.animateTo({ duration: 410, curve: curves.interpolatingSpring(0, 1, 270, 30),
          onFinish: () => { if (seq === this.avatarSequence) { this.cancelAvatarMove(); } }
        }, () => {
          this.avatarX = left;
          this.avatarY = top;
          this.avatarScale = 1;
        });
      } catch (_) { this.cancelAvatarMove(); }
    };
    ui.postFrameCallback(new NextFrame(move));
  }

  private openUser(username: string, screenName: string, photo: string = '', area?: Area): void {
    if (username === '') {
      this.toast('无法查看该用户');
      return;
    }
    this.blurInput();
    this.cancelAvatarMove();
    this.rememberLayer('user');
    this.userReqSeq = this.userReqSeq + 1;
    const seq: number = this.userReqSeq;
    this.userProfile = emptyUserUi();
    this.userProfile.username = username;
    this.userRefreshing = false;
    this.userProfile.screenName = screenName;
    this.userProfile.avatarUrl = photo;
    this.userLoading = true;
    this.userError = '';
    this.userFollowBusy = false;
    this.userPostsFailed = false;
    this.userKeys = new Set<string>();
    this.userPostsSource.setItems([]);
    this.userPosts = [];
    this.userPostsHasMore = false;
    this.userPostsLoading = false;
    this.userPostsCursor = null;
    this.userPostsSeq = this.userPostsSeq + 1;
    this.pushStack('user');
    if (area && this.animEnabled) { this.startAvatarMove(area, photo, screenName); }
    try {
      this.userScroller.scrollToIndex(0, false);
    } catch (err) {
    }
    this.loadUserProfile(username, seq);
  }

  private async loadUserProfile(username: string, seq: number): Promise<void> {
    try {
      const p: UserUi = await JikeApi.get().getProfile(username);
      if (seq !== this.userReqSeq) {
        return;
      }
      this.userProfile = p;
      if (!this.userProfile.username) { this.userProfile.username = username; }
      this.userLoading = false;
      this.userError = '';
      const uname: string = p.username !== '' ? p.username : username;
      this.userPostsSeq = this.userPostsSeq + 1;
      this.loadUserPosts(uname, true);
    } catch (err) {
      if (seq !== this.userReqSeq) {
        return;
      }
      const e: Error = err as Error;
      this.userLoading = false;
      this.userError = this.offline ? '网络已断开，请稍后重试' : (e.message || '加载用户信息失败');
    }
  }

  private async loadUserPosts(username: string, reset: boolean): Promise<void> {
    if (this.offline) { return; }
    if (!username || (!reset &&
      (this.userPostsLoading || !this.userPostsHasMore || this.userPostsCursor === null))) { return; }
    const seq = ++this.userPostsSeq;
    this.userPostsLoading = true;
    this.userPostsFailed = false;
    try {
      const cursor = reset ? null : this.userPostsCursor;
      const page = await this.profilePage(username, cursor, [], reset ? undefined : this.userPostsSource);
      if (seq !== this.userPostsSeq) { return; }
      this.trackCursor(this.userKeys, cursor, page);
      const list = reset ? page.items : this.userPosts.concat(page.items);
      this.userPosts = list;
      if (reset) { this.userPostsSource.setItems(list); }
      else { this.userPostsSource.append(list, page.items); }
      this.userPostsCursor = page.next;
      this.userPostsHasMore = page.next !== null;
      this.userPostsFailed = page.stalled;
    } catch (_) {
      if (seq === this.userPostsSeq) { this.userPostsFailed = true; }
    } finally {
      if (seq === this.userPostsSeq) { this.userPostsLoading = false; }
    }
    if (seq === this.userPostsSeq) { this.schedulePaging(); }
  }

  // 他人主页下拉刷新
  private async refreshCurrentUser(): Promise<void> {
    if (this.userRefreshing || this.userFollowBusy || this.userLoading || this.offline) { return; }
    const uname = this.userProfile.username;
    if (!uname) { return; }
    const seq = this.userReqSeq;
    const started = Date.now();
    this.userRefreshing = true;
    try {
      const profile = await JikeApi.get().getProfile(uname);
      if (seq !== this.userReqSeq || this.screen !== 'user') { return; }
      if (!profile.username) { profile.username = uname; }
      this.userProfile = profile;
      await this.loadUserPosts(uname, true);
    } catch (_) {
      if (seq === this.userReqSeq && this.screen === 'user') { this.toast('主页刷新失败，请重试'); }
    } finally {
      setTimeout(() => {
        if (seq === this.userReqSeq) { this.userRefreshing = false; }
      }, Math.max(0, 520 - (Date.now() - started)));
    }
  }

  private nearProfileEnd(last: number, mine: boolean): void {
    if (!this.canPage(mine)) { return; }
    const size = mine ? this.myPosts.length : this.userPosts.length;
    if (last < size - 4) { return; }
    this.cancelPaging();
    if (mine) { this.loadMoreMyPosts(); }
    else { this.loadUserPosts(this.userProfile.username, false); }
  }

  private async toggleFollow(): Promise<void> {
    if (this.userFollowBusy || this.userRefreshing) {
      return;
    }
    const seq = this.userReqSeq;
    const uname: string = this.userProfile.username;
    if (uname === '') {
      return;
    }
    const prev: UserUi = copyUserUi(this.userProfile);
    const want: boolean = !prev.following;
    const optimistic: UserUi = copyUserUi(prev);
    optimistic.following = want;
    optimistic.followerCount = optimistic.followerCount + (want ? 1 : -1);
    if (optimistic.followerCount < 0) {
      optimistic.followerCount = 0;
    }
    this.userProfile = optimistic;
    this.userFollowBusy = true;
    try {
      if (want) {
        await JikeApi.get().followUser(uname);
      } else {
        await JikeApi.get().unfollowUser(uname);
      }
      if (seq !== this.userReqSeq) { return; }
      this.toast(want ? '已关注' : '已取消关注');
    } catch (err) {
      if (seq !== this.userReqSeq) { return; }
      this.userProfile = prev;
      const e: Error = err as Error;
      this.toast('操作失败：' + (e.message !== undefined ? e.message : '未知错误'));
    }
    this.userFollowBusy = false;
  }

  /* ------------------------------ 关注 / 粉丝列表 ------------------------------ */

  private openUserList(kind: string, username: string, title: string): void {
    if (username === '') {
      this.toast('无法获取用户列表');
      return;
    }
    this.blurInput();
    this.rememberLayer('userList');
    this.userListKind = kind;
    this.userListUsername = username;
    this.userListTitle = title;
    this.userListUsers = [];
    this.userListCursor = null;
    this.userListHasMore = false;
    this.userListError = '';
    this.userListLoading = false;
    this.userListLoadingMore = false;
    this.userListSeq = this.userListSeq + 1;
    this.pushStack('userList');
    try {
      this.userListScroller.scrollToIndex(0, false);
    } catch (err) {
    }
    this.loadUserList(true);
  }

  private async loadUserList(reset: boolean): Promise<void> {
    if (this.userListLoadingMore || this.userListLoading || (!reset && (!this.userListHasMore || this.userListCursor === null))) {
      return;
    }
    const seq: number = this.userListSeq;
    if (reset) {
      this.userListLoading = true;
      this.userListError = '';
    } else {
      this.userListLoadingMore = true;
    }
    try {
      const page = this.userListKind === 'following'
        ? await JikeApi.get().getUserFollowingList(this.userListUsername, 20, reset ? null : this.userListCursor)
        : await JikeApi.get().getUserFollowerList(this.userListUsername, 20, reset ? null : this.userListCursor);
      if (seq !== this.userListSeq) { return; }
      const merged: UserUi[] = reset ? [] : this.userListUsers.slice();
      const seen: Set<string> = new Set();
      if (!reset) {
        for (const u of this.userListUsers) {
          seen.add(u.username || u.id);
        }
      }
      for (const u of page.users) {
        const key: string = u.username || u.id;
        if (key && !seen.has(key)) {
          seen.add(key);
          merged.push(u);
        }
      }
      this.userListUsers = merged;
      this.userListCursor = page.loadMoreKey;
      this.userListHasMore = this.hasNextPage(this.userListCursors, reset, page.loadMoreKey, page.users.length);
    } catch (err) {
      if (seq === this.userListSeq) {
        if (reset) {
          const e: Error = err as Error;
          this.userListError = e.message !== undefined ? e.message : '加载失败';
        } else {
          this.toast('加载更多失败');
        }
      }
    }
    if (seq === this.userListSeq) {
      this.userListLoading = false;
      this.userListLoadingMore = false;
    }
  }

  private openSearch(): void {
    if (this.screen !== 'main') { return; }
    this.searchPressed = false;
    this.blurInput();
    this.searchCategory = 0;
    this.searchingTopics = false;
    this.topicLookupFailed = false;
    this.keyword = '';
    this.searchPosts = [];
    this.searchUsers = [];
    this.searchTopics = [];
    this.searchDone = false;
    this.searchError = '';
    this.searching = false;
    this.searchSeq = this.searchSeq + 1;
    const show = (): void => { this.pushStack('search'); };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: 320, curve: Curve.FastOutSlowIn }, show);
    } else { show(); }
  }

  private async openCompose(): Promise<void> {
    const epoch = this.sessionEpoch;
    if (this.composePrefs === null) {
      if (this.preferencesReady !== null) {
        await this.preferencesReady;
      } else {
        await this.refreshProfile();
      }
      if (epoch !== this.sessionEpoch || this.screen !== 'main') { return; }
      if (this.composePrefs === null) {
        this.toast('无法读取账号草稿，本次编辑暂不能保存到本机');
      }
    }
    this.blurInput();
    this.composeTopicPickerOpen = false;
    this.resetBar();
    this.screen = 'compose';
  }

  private closeTopLayer(layer: string): void {
    const end = this.screenStack.length - 1;
    if (end < 1 || this.screenStack[end] !== layer) { return; }
    const resume = this.resumes[end - 1];
    this.resumes.length = end - 1;
    this.screenStack = this.screenStack.slice(0, end);
    this.screen = this.screenStack[end - 1];
    if (resume !== undefined) { resume(); }
  }

  private blurInput(): void {
    try {
      this.getUIContext().getFocusController().clearFocus();
    } catch (err) {
      // 忽略失焦异常
    }
  }

  private closeDetail(): void {
    if (this.screen !== 'detail') {
      return;
    }
    this.detailReqSeq = this.detailReqSeq + 1;
    const showTarget = (): void => {
      this.closeTopLayer('detail');
    };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: 280, curve: Curve.FastOutSlowIn }, showTarget);
    } else {
      showTarget();
    }
  }

  private closeTopic(): void {
    if (this.screen !== 'topic') {
      return;
    }
    this.topicReqSeq = this.topicReqSeq + 1;
    this.closeTopLayer('topic');
  }

  private closeSearch(): void {
    if (this.screen !== 'search') {
      return;
    }
    this.blurInput();
    this.searchSeq++;
    this.searching = false;
    this.searchingTopics = false;
    const hide = (): void => { this.closeTopLayer('search'); };
    if (this.animEnabled) {
      this.getUIContext().animateTo({ duration: 260, curve: Curve.FastOutSlowIn }, hide);
    } else { hide(); }
  }

  private closeUser(): void {
    if (this.screen !== 'user') {
      return;
    }
    this.userReqSeq = this.userReqSeq + 1;
    this.userPostsSeq = this.userPostsSeq + 1;
    this.userRefreshing = false;
    this.cancelAvatarMove();
    this.closeTopLayer('user');
  }

  private closeUserList(): void {
    if (this.screen !== 'userList') {
      return;
    }
    this.userListSeq = this.userListSeq + 1;
    this.closeTopLayer('userList');
  }

  private handleScreenBack(): void {
    if (this.screen === 'detail') {
      this.closeDetail();
    } else if (this.screen === 'topic') {
      this.closeTopic();
    } else if (this.screen === 'search') {
      this.closeSearch();
    } else if (this.screen === 'user') {
      this.closeUser();
    } else if (this.screen === 'userList') {
      this.closeUserList();
    } else if (this.screen === 'visitors') {
      this.closeVisitors();
    } else if (this.screen === 'compose') {
      this.cancelCompose();
    } else if (this.screen === 'settings') {
      if (this.profileEditor) { this.closeProfileEditor(); return; }
      this.profileOptions = false;
      this.screen = 'main';
    }
  }

  private cancelCompose(): void {
    if (this.composeSending) {
      this.toast('正在发布，请稍候');
      return;
    }
    this.blurInput();
    const hasDraft: boolean = this.composeText.trim() !== '' || this.composeTopicId.trim() !== '' || this.composeImages.length > 0;
    if (!hasDraft) {
      this.composeText = '';
      this.composeTopicId = '';
      this.composeTopicName = '';
      this.composeImages = [];
      this.composeTopicPickerOpen = false;
      this.screen = 'main';
      return;
    }
    const epoch = this.sessionEpoch;
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: '保留这次编辑？',
        message: '保存草稿后，下次打开发布页会自动恢复文字与所选圈子（图片不保留）。',
        buttons: [
          { text: '继续编辑', color: this.accentInk() },
          { text: '保存草稿', color: this.accentInk() },
          { text: '放弃', color: '#D93025' }
        ]
      }).then(async (res) => {
        if (epoch !== this.sessionEpoch) { return; }
        if (res.index === 1) {
          const saved = await this.saveComposeDraft();
          if (epoch !== this.sessionEpoch || this.screen !== 'compose') { return; }
          if (!saved) {
            this.toast('草稿保存失败，已保留编辑内容');
            return;
          }
          this.composeImages = [];
          this.composeTopicPickerOpen = false;
          this.screen = 'main';
          this.toast('草稿已保存');
        } else if (res.index === 2) {
          this.composeText = '';
          this.composeTopicId = '';
          this.composeTopicName = '';
          this.composeImages = [];
          this.composeTopicPickerOpen = false;
          this.clearComposeDraft();
          this.screen = 'main';
        }
      }).catch(() => {
      });
    } catch (err) {
      this.screen = 'main';
    }
  }

  private confirmLogout(): void {
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: '退出登录',
        message: '退出后需要重新扫码或使用手机号验证码登录。',
        buttons: [
          { text: '取消', color: this.accentInk() },
          { text: '退出登录', color: '#D93025' }
        ]
      }).then((res) => {
        if (res.index === 1) {
          this.doLogout();
        }
      }).catch(() => {
      });
    } catch (err) {
    }
  }

  private resetFeedHeader(): void {
    this.headerCollapsed = false;
    this.lastFeedOffset = 0;
    this.feedTravel = 0;
  }

  private trackFeed(dy: number): void {
    if (!dy || this.activeTab !== 0) { return; }
    const y = Math.max(0, this.lastFeedOffset + dy);
    if (y <= 2) {
      this.resetFeedHeader();
      return;
    }
    this.lastFeedOffset = y;
    if (dy * this.feedTravel < 0) { this.feedTravel = 0; }
    this.feedTravel += dy;
    // 状态栏一旦随下滑收起，只在回到列表顶部时恢复；中途上滑不再重新出现，避免遮挡阅读
    if (!this.headerCollapsed && this.feedTravel > 24 && y > 48) { this.headerCollapsed = true; }
  }
  private cancelFeedRefresh(): void {
    if (this.refreshDelay !== -1) { clearTimeout(this.refreshDelay); }
    this.refreshDelay = -1;
    this.feedRefreshBusy = false;
    this.feedRefreshing = false;
  }

  private async refreshHome(): Promise<void> {
    if (this.feedRefreshBusy) { return; }
    this.feedRefreshBusy = true;
    this.feedRefreshing = true;
    const epoch = this.sessionEpoch;
    const started = Date.now();
    // 状态接口独立完成，慢请求不占住下拉刷新。
    if (this.showStories && !this.storiesLoading) { this.loadStories(true); }
    try {
      if (!this.feedLoading) { await this.loadFeed(true); }
    } finally {
      if (epoch === this.sessionEpoch && this.feedRefreshBusy) {
        const delay = Math.max(0, 680 - (Date.now() - started));
        this.refreshDelay = setTimeout(() => {
          if (epoch === this.sessionEpoch) { this.cancelFeedRefresh(); }
        }, delay);
      }
    }
  }

  private lastTabTap: number = -1;
  private lastTabAt: number = -1000;

  private handleTabTap(index: number): void {
    // 同一次触摸可能同时送达自定义标签与系统 Tabs。
    const now = Date.now();
    if (this.lastTabTap === index && now - this.lastTabAt < 180) { return; }
    this.lastTabAt = now;
    this.lastTabTap = index;
    this.switchTab(index);
  }
  private animateSelectedTab(): void {
    const selected = this.activeTab;
    this.tabPulses = [0, 0, 0, 0];
    this.tabOrbit = 0;
    if (!this.animEnabled) { return; }
    this.getUIContext().keyframeAnimateTo({}, [
      { duration: 65, curve: Curve.EaseInOut, event: () => {
        this.tabPulses[selected] = -0.32; if (selected === 1) { this.tabOrbit = -18; }
      } },
      { duration: 155, curve: Curve.EaseOut, event: () => {
        this.tabPulses[selected] = 1; if (selected === 1) { this.tabOrbit = 306; }
      } },
      { duration: 110, curve: Curve.EaseInOut, event: () => {
        this.tabPulses[selected] = -0.52; if (selected === 1) { this.tabOrbit = 382; }
      } },
      { duration: 90, curve: Curve.EaseInOut, event: () => {
        this.tabPulses[selected] = 0.24; if (selected === 1) { this.tabOrbit = 353; }
      } },
      { duration: 110, curve: Curve.EaseOut, event: () => {
        this.tabPulses[selected] = 0; if (selected === 1) { this.tabOrbit = 360; }
      } }
    ]);
  }

  private switchTab(index: number): void {
    this.resetBar();
    this.cancelPaging();
    this.blurInput();
    const wasActive: number = this.activeTab;
    this.activeTab = index;
    if (wasActive !== index) { this.animateSelectedTab(); }
    if (index === 0) {
      if (wasActive === 0) {
        if (this.feedRefreshBusy) { return; }
        this.resetFeedHeader();
        if (this.feed.length > 0 && this.readOffset(this.feedScroller) > 2) {
          this.feedScroller.scrollToIndex(0, false, ScrollAlign.START);
        }
        this.refreshHome();
      } else {
        if (this.feed.length === 0 && !this.feedLoading) { this.loadFeed(true); }
        if (this.showStories && !this.storiesLoaded && !this.storiesLoading) { this.loadStories(true); }
      }
    } else if (index === 1) {
      this.seenDiscover = true;
      if (wasActive === 1 && this.discoverPosts.length > 0) {
        this.discoverScroller.scrollToIndex(0, this.animEnabled, ScrollAlign.START);
      }
      // 首次进入「发现」时加载动态广场的随机板块/随机内容；之后可用页内「换一批」刷新
      if (!this.discoverLoaded && !this.discoverLoading) {
        this.loadDiscover(true);
      }
    } else if (index === 2) {
      this.seenNotices = true;
      if (wasActive === 2 && this.notices.length > 0) {
        this.noticeScroller.scrollToIndex(0, this.animEnabled, ScrollAlign.START);
      }
      if (!this.noticesLoading && (wasActive === 2 || this.notices.length === 0 || this.unreadCount > 0)) {
        this.loadNotifications(true);
      }
    } else if (index === 3) {
      this.seenMe = true;
      if (wasActive === 3 && this.profileLoaded) {
        const offset = this.readOffset(this.meScroller);
        this.meScroller.scrollToIndex(0, false, ScrollAlign.START);
        if (offset <= 2) { this.refreshProfile(); }
        else { this.schedulePaging(); }
      } else if (!this.profileLoaded) { this.refreshProfile(); }
      else { this.schedulePaging(); }
    }
  }

  /* ------------------------------ 界面 ------------------------------ */

  build() {
    Stack() {
      if (this.screen === 'login') {
        Stack() { this.LoginView() }.width('100%').height('100%')
          .padding({ top: this.statusInset, bottom: this.gestureInset })
      } else if (this.screen === 'boot' || this.screenStack.length === 0 || this.screenStack[0] !== 'main') {
        Column() {
          BranchBirds({ yellow: this.isYellow(), moving: this.animEnabled, dark: this.darkNow() })
          Text('枝间').fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        // 主界面保活：话题 / 搜索 / 用户主页 / 关注粉丝列表 / 详情以覆盖层按栈叠加，返回逐层保留来源页和滚动位置
        Stack() {
          Stack() {
            this.MainView()
          }
          .width('100%')
          .height('100%')
          .hitTestBehavior(this.screen === 'main' ? HitTestMode.Default : HitTestMode.None)
          // 搜索按钮和目标页处在同一可见层，避免返回时父容器提前隐藏共享元素。
          if (this.activeTab === 1 || this.screenStack.indexOf('search') >= 0) {
            Stack({ alignContent: Alignment.BottomEnd }) {
              if (this.screenStack.indexOf('search') >= 0) {
                Stack() {
                  this.SearchView()
                }.width('100%').height('100%')
                  .padding({ top: this.statusInset, bottom: this.gestureInset })
                  .backgroundColor(this.pageBg()).borderRadius(0).clip(true)
                  .geometryTransition('discover_search').transition(TransitionEffect.IDENTITY)
                  .onTouch((event: TouchEvent) => { event.stopPropagation(); })
              } else if (this.screen === 'main' && !this.repostOpen && !this.storyOpen && !this.videoOpen) {
                this.DiscoverSearchButton()
              }
            }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
          }
          Stack() {
          if (this.screenStack.indexOf('topic') >= 0) {
            Stack() {
              ForEach([this.topicKey], (key: number) => {
                this.TopicView()
              }, (key: number) => 'topic_' + key)
            }
            .width('100%')
            .height('100%')
            .onTouch((event: TouchEvent) => {
              event.stopPropagation();
            })
            .zIndex(this.screenStack.lastIndexOf('topic') + 1)
          }

          if (this.screenStack.indexOf('user') >= 0) {
            Stack() {
              ForEach([this.userKey], (key: number) => {
                this.UserView()
              }, (key: number) => 'user_' + key)
            }
            .width('100%')
            .height('100%')
            .onTouch((event: TouchEvent) => {
              event.stopPropagation();
            })
            .zIndex(this.screenStack.lastIndexOf('user') + 1)
          }

          if (this.screenStack.indexOf('userList') >= 0) {
            Stack() {
              ForEach([this.userListKey], (key: number) => {
                this.UserListView()
              }, (key: number) => 'userList_' + key)
            }
            .width('100%')
            .height('100%')
            .onTouch((event: TouchEvent) => {
              event.stopPropagation();
            })
            .zIndex(this.screenStack.lastIndexOf('userList') + 1)
          }

          if (this.screenStack.indexOf('visitors') >= 0) {
            Stack() {
              this.VisitorView()
            }
            .width('100%')
            .height('100%')
            .onTouch((event: TouchEvent) => {
              event.stopPropagation();
            })
            .zIndex(this.screenStack.lastIndexOf('visitors') + 1)
          }
          if (this.screenStack.indexOf('detail') >= 0) {
            Stack() {
              ForEach([this.detailKey], (key: number) => {
                this.DetailView()
              }, (key: number) => 'detail_' + key)
            }
            .width('100%')
            .height('100%')
            // 覆盖层拦截空白区域触摸，避免穿透到底下的列表
            .onTouch((event: TouchEvent) => {
              event.stopPropagation();
            })
            .zIndex(this.screenStack.lastIndexOf('detail') + 1)
          }

          if (this.screen === 'compose') {
            Stack() {
              this.ComposeView()
            }
            .width('100%')
            .height('100%')
            .zIndex(30)
          }

          if (this.screen === 'settings') {
            Stack() {
              this.SettingsView()
            }
            .width('100%')
            .height('100%')
            .onTouch((event: TouchEvent) => {
              event.stopPropagation();
            })
            .zIndex(30)
          }
          }
          .width('100%').height('100%')
          .padding({ top: this.statusInset, bottom: this.gestureInset })
          .hitTestBehavior(this.screen === 'main' || this.screen === 'search' ? HitTestMode.None : HitTestMode.Default)
          if (this.screen !== 'main' && this.screen !== 'search') {
            // 只绘制系统栏范围，避免全屏占位组件拦截二级页面的点击。
            Row().width('100%').height(this.statusInset).backgroundColor(this.pageBg())
              .position({ x: 0, y: 0 }).hitTestBehavior(HitTestMode.None)
            Row().width('100%').height(this.gestureInset).backgroundColor(this.pageBg())
              .position({ x: 0, y: '100%' }).translate({ y: -this.gestureInset }).hitTestBehavior(HitTestMode.None)
          }
        }
        .width('100%')
        .height('100%')
      }
      if ((this.screen === 'main' || this.screen === 'compose') && !this.repostOpen && !this.storyOpen &&
        !this.storyComposeOpen && !this.previewOpen && !this.videoOpen && !this.browserAddress) {
        this.ComposeButton()
      }
      // 圈子选择弹窗：底部半屏面板（固定贴底 + 顶部圆角），包含最近使用与圈子搜索
      if (this.screen === 'compose' && this.composeTopicPickerOpen) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#66000000')
            .transition(this.animEnabled ? TransitionEffect.OPACITY.animation({ duration: 240 }) : TransitionEffect.IDENTITY)
            .onClick(() => {
              this.dismissTopicPicker();

            })
          Stack() {
            Column() {
              // 顶部拖拽指示条
              Row()
                .width(36)
                .height(4)
                .borderRadius(2)
                .backgroundColor(this.pc('#D9D9DE', '#48484A'))
                .margin({ bottom: 10 })
              Row() {
                Text('选择圈子').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
                Blank()
                Button('关闭').height(36).backgroundColor(Color.Transparent).fontSize(14).fontColor(this.accentInk()).onClick(() => {
                  this.dismissTopicPicker();

                })
              }
              .width('100%')
              .margin({ bottom: 10 })
              Row() {
                TextInput({ placeholder: '搜索圈子名称', text: this.composeTopicKeyword })
                  .layoutWeight(1)
                  .height(40)
                  .fontSize(14)
                  .fontColor(this.tc('#111111'))
                  .placeholderColor(this.tc('#999999'))
                  .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
                  .borderRadius(10)
                  .onChange((value: string) => {
                    this.composeTopicKeyword = value;
                    this.composeTopicSearchSeq++;
                    this.composeTopicSearching = false;
                    this.composeTopicResults = [];
                  })
                  .onSubmit(() => {
                    this.searchComposeTopics();
                  })
                Button('搜索')
                  .height(40)
                  .margin({ left: 8 })
                  .backgroundColor(this.accentBg())
                  .fontColor(this.onAccent())
                  .onClick(() => {
                    this.searchComposeTopics();
                  })
              }
              .width('100%')

              Button({ type: ButtonType.Normal }) {
                Row({ space: 10 }) {
                  Column({ space: 3 }) {
                    Text('不添加到圈子').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
                    Text('将动态发布到个人主页，不关联圈子').fontSize(12).fontColor(this.tc('#777777'))
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  if (!this.composeTopicId) {
                    SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([this.accentInk()])
                  }
                }.width('100%')
              }.width('100%').padding(12).borderRadius(16).backgroundColor(this.accentSoftBg())
                .margin({ top: 12, bottom: 6 }).onClick(() => { this.clearComposeTopic(); })

              Scroll() {
                Column() {
                  if (this.composeTopicSearching) {
                    Row() {
                      LoadingProgress().width(18).height(18)
                      Text('搜索圈子中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
                    }
                    .margin({ top: 14 })
                  } else if (this.composeTopicKeyword.trim() === '') {
                    if (this.recentTopics.length > 0) {
                      Text('最近使用')
                        .fontSize(12).fontColor(this.tc('#999999')).width('100%').margin({ top: 12, bottom: 8 })
                      Flex({ wrap: FlexWrap.Wrap }) {
                        ForEach(this.recentTopics, (t: TopicUi) => {
                          Text('#' + t.content)
                            .fontSize(13)
                            .fontColor(this.tc('#111111'))
                            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                            .backgroundColor(this.pc('#F1F2F4', '#252528'))
                            .borderRadius(16)
                            .margin({ right: 8, bottom: 8 })
                            .onClick(() => {
                              this.selectComposeTopic(t.id, t.content);
                            })
                        }, (t: TopicUi) => 'recent_' + t.id)
                      }
                      .width('100%')
                    } else {
                      Text('输入关键词搜索圈子，选择后动态会同步发布到该圈子').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 16 })
                    }
                  } else if (this.composeTopicResults.length > 0) {
                    ForEach(this.composeTopicResults, (t: TopicUi) => {
                      Row() {
                        this.UserAvatar('', t.content, 32)
                        Column() {
                          Text(t.content).fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
                          if (t.briefIntro !== '') {
                            Text(t.briefIntro).fontSize(11).fontColor(this.tc('#999999')).maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                          }
                        }
                        .alignItems(HorizontalAlign.Start)
                        .margin({ left: 10 })
                        .layoutWeight(1)
                      }
                      .width('100%')
                      .padding({ top: 9, bottom: 9 })
                      .onClick(() => {
                        this.selectComposeTopic(t.id, t.content);
                      })
                    }, (t: TopicUi) => 'pick_' + t.id)
                  } else {
                    Text('没有找到相关圈子').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 16 })
                  }
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .layoutWeight(1)
              .margin({ top: 8 })
              .align(Alignment.TopStart)

            }
            .width('100%')
            .height('100%')
            .padding({ left: 18, right: 18, top: 10, bottom: 16 + this.gestureInset })
            .backgroundColor(this.pc('#EAF9FAFD', '#E9161C1D'))
          }
          .width('100%')
          .height('68%')
          .backgroundColor(this.hasGlass ? Color.Transparent : this.pc('#CFFFFFFF', '#C01C1C1E'))
          .backgroundBlurStyle(this.surfaceBlur())
          .systemMaterial(this.surfaceMaterial(this.darkNow(), true))
          .borderRadius({ topLeft: 28, topRight: 28 })
          .border({ width: { top: 1 }, color: this.pc('#EEF0F2', '#2C2C2E') })
          .shadow({ radius: 28, color: '#33000000', offsetY: -6 })
          .clip(true)
          .transition(this.pickerTransition())
        }
        .width('100%')
        .height('100%')
        .zIndex(38)
      }
      if (this.avatarMoving && this.screen === 'user') {
        Stack() { this.UserAvatar(this.avatarPicture, this.avatarLabel, 56) }
          .width(56).height(56).position({ x: 0, y: 0 })
          .translate({ x: this.avatarX, y: this.avatarY })
          .scale({ x: this.avatarScale, y: this.avatarScale })
          .hitTestBehavior(HitTestMode.None).zIndex(35)
      }
      if (this.screen === 'settings' && this.profileEditor) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column().width('100%').height('100%').backgroundColor('#60000000')
            .onClick(() => { this.closeProfileEditor(); })
          this.ProfileEditorPanel()
        }.width('100%').height('100%').padding({ top: this.statusInset }).zIndex(39)
      }
      if (this.storyOpen) {
        Stack() {
          this.StoryViewer()
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.statusInset, bottom: this.gestureInset }).backgroundColor('#000000')
        .onTouch((event: TouchEvent) => {
          event.stopPropagation();
        })
        .zIndex(40)
      }
      if (this.storyComposeOpen) {
        Stack() {
          this.StoryComposeView()
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.statusInset, bottom: this.gestureInset }).backgroundColor(this.pageBg())
        .onTouch((event: TouchEvent) => {
          event.stopPropagation();
        })
        .zIndex(42)
      }
      if (this.repostOpen) {
        Stack() { this.RepostView() }.width('100%').height('100%')
          .padding({ top: this.statusInset, bottom: this.gestureInset }).zIndex(44)
      }
      if (this.videoOpen) {
        Stack() { this.VideoPreview() }.width('100%').height('100%')
          .padding({ top: this.statusInset, bottom: this.gestureInset }).backgroundColor('#000000').zIndex(45)
      }
      if (this.previewOpen) {
        Stack() {
          Column().width('100%').height('100%').backgroundColor('#000000')
            .opacity(this.backdropAlpha).hitTestBehavior(HitTestMode.Block)
          Stack() { this.ImageViewer() }.width('100%').height('100%')
            .padding({ top: this.statusInset, bottom: this.gestureInset })
        }.width('100%').height('100%').zIndex(46)
      }
      if (this.browserAddress) {
        Stack() {
          WebPreview({
            initial: this.browserAddress, dark: this.darkNow(), surfaceColor: this.pageBg(),
            material: this.surfaceMaterial(this.darkNow()), toolbarBlur: this.surfaceBlur(),
            onBack: () => { this.browserBack(); },
            onClose: () => { this.closeBrowser(); },
            onCopy: (address: string) => { this.copyText(address); },
            onReady: (controller: webview.WebviewController) => { this.browserController = controller; }
          })
        }.width('100%').height('100%').backgroundColor(this.pageBg())
          .padding({ top: this.statusInset, bottom: this.gestureInset }).zIndex(55)
      }
      if (this.offline && !this.browserAddress && !this.storyOpen && !this.previewOpen && !this.videoOpen &&
        !this.storyComposeOpen && !this.repostOpen && !this.emptyOfflineTab()) {
        Stack({ alignContent: Alignment.Bottom }) {
          Row({ space: 12 }) {
            Text('网络已断开').fontSize(13).fontColor(this.tc('#555555'))
            Text('重试').fontSize(13).fontWeight(FontWeight.Bold).fontColor(this.accentInk())
          }
          .padding({ left: 18, right: 18 }).height(40).borderRadius(20)
          .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
          .backgroundBlurStyle(this.surfaceBlur())
          .systemMaterial(this.surfaceMaterial(this.darkNow())).border({ width: 1, color: this.cardBorder() })
          .margin({ bottom: this.gestureInset + (this.screen === 'main' ? 92 : 12) })
          .onClick(() => { this.checkNetwork(true); })
        }
        .width('100%').height('100%').zIndex(50).hitTestBehavior(HitTestMode.Transparent)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.storyOpen || this.videoOpen ? '#000000' : this.pageBg())
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAreaChange((oldValue: Area, newValue: Area) => {
      this.pageWidth = this.areaNumber(newValue.width);
      this.pageHeight = this.areaNumber(newValue.height);
      const ox: Length | undefined = newValue.globalPosition.x;
      const oy: Length | undefined = newValue.globalPosition.y;
      if (ox !== undefined) {
        this.pageOriginX = this.areaNumber(ox);
      }
      if (oy !== undefined) {
        this.pageOriginY = this.areaNumber(oy);
      }
    })
    .clip(true)
  }

  @Builder
  LoginView() {
    Scroll() {
      Column() {
        Image($r('app.media.icon')).width(76).height(76).borderRadius(22).margin({ top: 52 })
          .accessibilityLevel('no')
        Text($r('app.string.EntryAbility_label')).fontSize(30).fontWeight(FontWeight.Bold)
          .letterSpacing(3).fontColor(this.tc('#111111')).margin({ top: 12 })
        Text('在枝间，听见彼此。').fontSize(14).fontColor(this.accentInk()).margin({ top: 5 })

        // 登录方式切换：扫码 / 手机号验证码
        Row() {
          Button('扫码登录', { type: ButtonType.Capsule }).padding(0)
            .fontSize(14)
            .fontWeight(this.loginMode === 'qr' ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.loginMode === 'qr' ? this.onAccent() : this.tc('#666666'))
            .height(34)
            .layoutWeight(1)
            .backgroundColor(this.loginMode === 'qr' ? this.accentBg() : Color.Transparent)
            .borderRadius(15)
            .onClick(() => {
              this.switchLoginMode('qr');
            })
          Button('手机号登录', { type: ButtonType.Capsule }).padding(0)
            .fontSize(14)
            .fontWeight(this.loginMode === 'phone' ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.loginMode === 'phone' ? this.onAccent() : this.tc('#666666'))
            .height(34)
            .layoutWeight(1)
            .backgroundColor(this.loginMode === 'phone' ? this.accentBg() : Color.Transparent)
            .borderRadius(15)
            .onClick(() => {
              this.switchLoginMode('phone');
            })
        }
        .width('86%')
        .padding(4)
        .margin({ top: 24 })
        .borderRadius(19)
        .backgroundColor(this.pc('#F1F2F4', '#2C2C2E'))
        .border({ width: 1, color: this.pc('#E6E8EC', '#3A3A3C') })

        Column() {
          if (this.loginMode === 'qr') {
            Stack() {
              if (this.qrPayload !== '') {
                QRCode(this.qrPayload)
                  .width('86%').aspectRatio(1).color('#000000').backgroundColor('#FFFFFF')
                  .accessibilityText('登录二维码')
              } else {
                Column({ space: 4 }) {
                  BranchBirds({ yellow: this.isYellow(), moving: this.loginBusy && this.animEnabled, dark: this.darkNow() })
                  Text(this.loginBusy ? '正在生成二维码…' : '点击下方按钮生成二维码')
                    .fontSize(13).fontColor(this.tc('#555555'))
                }
                .width('100%').height('100%').justifyContent(FlexAlign.Center)
                .backgroundColor(this.isYellow() ? this.pc('#FFF9E6', '#1C1C1E') : this.pc('#F2F7F3', '#172D28'))
              }
            }
            .width('100%').constraintSize({ maxWidth: 236 }).aspectRatio(1)
            .backgroundColor('#FFFFFF')
            .borderRadius(16).clip(true)

            if (this.loginStatus !== '') {
              Text(this.loginStatus)
                .fontSize(12).fontColor(this.tc('#888888')).margin({ top: 12 })
                .textAlign(TextAlign.Center).width('100%')
            }
            if (this.loginError !== '') {
              Text(this.loginError)
                .fontSize(12).fontColor(this.tc('#D93025')).margin({ top: 8 })
                .textAlign(TextAlign.Center).width('100%')
            }

            Button(this.qrPayload === '' ? '生成登录二维码' : '重新生成二维码')
              .width('100%')
              .height(44)
              .margin({ top: 16 })
              .backgroundColor(this.accentBg())
              .fontColor(this.onAccent())
              .enabled(!this.loginBusy || this.qrPayload !== '')
              .onClick(() => {
                this.startQrLogin();
              })
          } else {
            // 手机号输入
            Row() {
              Text('+86')
                .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
                .margin({ right: 8 })
              TextInput({ placeholder: '请输入手机号', text: this.phoneNumber })
                .enabled(!this.smsSending && !this.smsLoginBusy)
                .type(InputType.PhoneNumber)
                .maxLength(24)
                .layoutWeight(1)
                .height(44)
                .fontSize(15)
                .fontColor(this.tc('#111111'))
                .placeholderColor(this.tc('#999999'))
                .backgroundColor(Color.Transparent)
                .onChange((value: string) => {
                  if (this.phoneNumber !== value) {
                    this.smsCode = '';
                    this.smsStatus = '';
                    this.smsError = '';
                  }
                  this.phoneNumber = value;
                })
            }
            .width('100%')
            .padding({ left: 14, right: 8 })
            .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
            .borderRadius(12)
            .border({ width: 1, color: this.pc('#E8EAEE', '#3A3A3C') })

            // 验证码输入 + 发送按钮
            Row() {
              TextInput({ placeholder: '短信验证码', text: this.smsCode })
                .type(InputType.Number)
                .enabled(!this.smsLoginBusy)
                .maxLength(6)
                .onSubmit(() => { this.loginBySms(); })
                .layoutWeight(1)
                .height(44)
                .fontSize(15)
                .fontColor(this.tc('#111111'))
                .placeholderColor(this.tc('#999999'))
                .backgroundColor(Color.Transparent)
                .onChange((value: string) => {
                  this.smsCode = value;
                  this.smsError = '';
                })
              Button(this.smsCountdown > 0 ? this.smsCountdown + 's 后重发' : (this.smsSending ? '发送中…' : '获取验证码'))
                .height(36)
                .fontSize(12)
                .margin({ left: 6, right: 8 })
                .backgroundColor(this.accentBg())
                .fontColor(this.onAccent())
                .enabled(!this.smsSending && this.smsCountdown === 0 && !this.smsLoginBusy)
                .onClick(() => {
                  this.sendSms();
                })
            }
            .width('100%')
            .margin({ top: 10 })
            .padding({ left: 4 })
            .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
            .borderRadius(12)
            .border({ width: 1, color: this.pc('#E8EAEE', '#3A3A3C') })

            if (this.smsStatus !== '') {
              Text(this.smsStatus).fontSize(12).fontColor(this.tc('#2E7D32')).margin({ top: 10 }).width('100%')
            }
            if (this.smsError !== '') {
              Text(this.smsError).fontSize(12).fontColor(this.tc('#D93025')).margin({ top: 10 }).width('100%')
            }

            Button(this.smsLoginBusy ? '登录中…' : '登录')
              .width('100%')
              .height(44)
              .margin({ top: 20 })
              .backgroundColor(this.accentBg())
              .fontColor(this.onAccent())
              .enabled(!this.smsLoginBusy && !this.smsSending)
              .onClick(() => {
                this.loginBySms();
              })

            Text('未注册的手机号验证后可能创建即刻账号')
              .fontSize(11).fontColor(this.tc('#999999')).margin({ top: 12 }).width('100%')
              .textAlign(TextAlign.Center)
          }
        }
        .width('86%')
        .padding(20)
        .margin({ top: 14 })
        .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
        .backgroundBlurStyle(this.surfaceBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
        .border({ width: 1.5, color: this.hasGlass ? (this.darkNow() ? '#40FFFFFF' : '#A6FFFFFF') : this.barBorder() })
        .borderRadius(24)
        .shadow({ radius: 30, color: this.darkNow() ? '#73000000' : '#3D101828', offsetY: 11 })
        .systemMaterial(this.surfaceMaterial(this.darkNow(), true))

        Text('枝间由独立开发者制作，与即刻官方无关。')
          .fontSize(12).fontColor(this.tc('#555555')).margin({ top: 18 }).width('88%').textAlign(TextAlign.Center)
        Text(this.loginMode === 'qr' ? '请使用即刻 App 扫码，并在手机上确认登录。' : '使用即刻账号登录，目前仅支持 +86 手机号。')
          .fontSize(11).fontColor(this.tc('#666666')).margin({ top: 5 }).width('88%').textAlign(TextAlign.Center)
      }
      .width('100%')
      .padding({ bottom: 40 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .transition(this.scaleTransition(0.96))
  }
  private emptyOfflineTab(): boolean {
    if (this.screen !== 'main') { return false; }
    if (this.activeTab === 0) { return !this.feed.length; }
    if (this.activeTab === 1) { return !this.discoverPosts.length; }
    if (this.activeTab === 2) { return !this.notices.length; }
    return !this.myUsername();
  }

  @Builder
  OfflinePanel() {
    Column({ space: 12 }) {
      BranchBirds({ yellow: this.isYellow(), dark: this.darkNow(), moving: false })
      Text('暂时没有网络').fontSize(19).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
      Text('请检查无线网络或移动数据，恢复连接后会自动加载')
        .fontSize(13).fontColor(this.tc('#666666')).textAlign(TextAlign.Center)
      Button('重新连接').height(42).margin({ top: 8 })
        .backgroundColor(this.accentBg()).fontColor(this.onAccent())
        .onClick(() => { this.checkNetwork(true); })
    }
    .width('100%').height('100%').padding({ left: 32, right: 32, bottom: 72 })
    .justifyContent(FlexAlign.Center).backgroundColor(this.pageBg())
  }
  @Builder
  MainView() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 隐藏非当前页，保留列表滚动状态，避免透明页面继续参与绘制或抢手势。
        Stack() {
          Stack() { this.FeedView() }
              .width('100%').height('100%')
              .visibility(this.activeTab === 0 ? Visibility.Visible : Visibility.Hidden)
              .hitTestBehavior(this.activeTab === 0 ? HitTestMode.Default : HitTestMode.None)
              .opacity(this.activeTab === 0 ? 1 : 0)
              .animation({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn })
          if (this.seenDiscover || this.activeTab === 1) {
            Stack() { this.DiscoverView() }
              .width('100%').height('100%')
              .visibility(this.activeTab === 1 ? Visibility.Visible : Visibility.Hidden)
              .hitTestBehavior(this.activeTab === 1 ? HitTestMode.Default : HitTestMode.None)
              .opacity(this.activeTab === 1 ? 1 : 0)
              .animation({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn })
          }
          if (this.seenNotices || this.activeTab === 2) {
            Stack() { this.NoticeView() }
              .width('100%').height('100%')
              .visibility(this.activeTab === 2 ? Visibility.Visible : Visibility.Hidden)
              .hitTestBehavior(this.activeTab === 2 ? HitTestMode.Default : HitTestMode.None)
              .opacity(this.activeTab === 2 ? 1 : 0)
              .animation({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn })
          }
          if (this.seenMe || this.activeTab === 3) {
            Stack() { this.MeView() }
              .width('100%').height('100%')
              .visibility(this.activeTab === 3 ? Visibility.Visible : Visibility.Hidden)
              .hitTestBehavior(this.activeTab === 3 ? HitTestMode.Default : HitTestMode.None)
              .opacity(this.activeTab === 3 ? 1 : 0)
              .animation({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn })
          }
        }
        .width('100%')
        .layoutWeight(1)
      .clip(false)
      }
      .width('100%')
      .height('100%')

      if (this.offline && this.emptyOfflineTab()) {
        this.OfflinePanel()
      }

      // 状态栏下保留滚动内容，只用同色透明渐变保障白色或黑色图标的对比度。
      Row().width('100%').height(this.statusInset + 12).position({ x: 0, y: 0 }).zIndex(4)
        .linearGradient({ angle: 180, colors: [['#B3' + this.pageBg().slice(1), 0],
          ['#80' + this.pageBg().slice(1), 0.65], ['#00' + this.pageBg().slice(1), 1]] })
        .hitTestBehavior(HitTestMode.None)
      // 系统沉浸材质仅在原生浮动 TabBar 范围内生效。内容栈独立保留各页位置。
      Tabs({ barPosition: BarPosition.End, index: this.activeTab > 1 ? this.activeTab + 1 : this.activeTab }) {
        TabContent() {}.tabBar(this.TabItem('关注', 0))
        TabContent() {}.tabBar(this.TabItem('发现', 1))
        TabContent() {}.tabBar(this.ComposeSlot())
        TabContent() {}.tabBar(this.TabItem('通知', 2))
        TabContent() {}.tabBar(this.TabItem('我', 3))
      }
      .width('100%').height(80 + this.gestureInset).vertical(false).scrollable(false)
      .barMode(BarMode.Fixed).barHeight(60).barOverlap(true)
      .barBackgroundEffect(this.navigationGlass())
      .barFloatingStyle({
        barWidth: { smallBarWidth: '90%', mediumBarWidth: '90%', largeBarWidth: 520 },
        barBottomMargin: this.gestureInset + 6,
        maskColor: Color.Transparent,
        systemMaterial: this.surfaceMaterial(this.darkNow())
      })
      .animationDuration(0)
      .onContentWillChange((_from: number, to: number) => to !== 2)
      .onTabBarClick((index: number) => {
        if (index === 2) { this.openCompose(); return; }
        this.handleTabTap(index > 2 ? index - 1 : index);
      })
      .translate({ y: this.barHidden ? 104 + this.gestureInset : 0 })
      .opacity(this.barHidden ? 0 : 1)
      .animation({ duration: this.animEnabled ? (this.barHidden ? 160 : 260) : 0, curve: Curve.FastOutSlowIn })
      .visibility(this.screen === 'main' && !this.storyOpen && !this.storyComposeOpen &&
        !this.videoOpen && !this.repostOpen ? Visibility.Visible : Visibility.Hidden)
      .hitTestBehavior(this.barHidden ? HitTestMode.None : HitTestMode.Default)
    }
    .width('100%')
    .height('100%')
    .transition(this.scaleTransition(0.97))
  }

  @Builder
  TabItem(title: string, index: number) {
    Column() {
      Stack() {
        Stack() {
          if (index === 0) {
            SymbolGlyph(this.activeTab === index ? $r('sys.symbol.house_fill') : $r('sys.symbol.house'))
              .fontSize(22).fontColor([this.activeTab === index ? this.accentInk() : this.pc('#505058', '#D6D6DB')])
          } else if (index === 1) {
            Stack() {
              Circle().width(18).height(18).fill(Color.Transparent).strokeWidth(1.6)
                .stroke(this.activeTab === index ? this.accentInk() : this.pc('#505058', '#D6D6DB'))
              SymbolGlyph($r('sys.symbol.compass')).fontSize(15).rotate({ angle: 38 + (this.activeTab === index ? this.tabOrbit : 0) })
                .fontColor([this.activeTab === index ? this.accentInk() : this.pc('#505058', '#D6D6DB')])
            }.width(22).height(22)
          } else if (index === 2) {
            Stack({ alignContent: Alignment.TopEnd }) {
              SymbolGlyph($r('sys.symbol.bell')).fontSize(22)
                .fontColor([this.activeTab === index ? this.accentInk() : this.pc('#505058', '#D6D6DB')])
              if (this.unreadCount > 0) {
                Circle().width(8).height(8).fill(this.accentCoral()).translate({ x: 2 })
                  .accessibilityText('有未读通知')
              }
            }
          } else {
            SymbolGlyph($r('sys.symbol.person')).fontSize(22)
              .fontColor([this.activeTab === index ? this.accentInk() : this.pc('#505058', '#D6D6DB')])
          }
        }.width(24).height(23)
          .translate({ x: this.activeTab === index && index === 3 ? 3 * this.tabPulses[index] : 0,
            y: this.activeTab === index ? -this.tabPulses[index] * (index === 0 ? 6 : index === 3 ? 3 : 1) : 0 })
          .scale({ x: this.activeTab === index ? 1 + this.tabPulses[index] * (index === 0 ? -0.09 : 0.14) : 1,
            y: this.activeTab === index ? 1 + this.tabPulses[index] * (index === 0 ? 0.2 : 0.14) : 1 })
          .rotate({ angle: this.activeTab === index ? this.tabPulses[index] * (index === 2 ? -30 : index === 3 ? 14 : 0) : 0,
            centerY: index === 2 ? '10%' : '80%' })
      }.width(24).height(23)
      Text(title)
        .fontSize(12)
        .margin({ top: 3 })
        .fontColor(this.activeTab === index ? this.accentInk() : this.pc('#505058', '#D6D6DB'))
        .fontWeight(this.activeTab === index ? FontWeight.Medium : FontWeight.Normal)
      Divider()
        .width(16)
        .strokeWidth(2.5)
        .color(this.isYellow() ? '#FFD60A' : this.accentBg())
        .margin({ top: 3 })
        .opacity(this.activeTab === index ? 1 : 0)
        .scale({ x: this.activeTab === index ? 1 : 0.3, y: 1 })
        .animation({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  ComposeSlot() {
    Blank().width(46).height(46)
  }

  @Builder
  ComposeButton() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      Stack() {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(24).fontWeight(FontWeight.Bold).fontColor([this.onAccent()])
          .opacity(this.screen === 'compose' ? 0 : 1).rotate({ angle: this.screen === 'compose' ? 90 : 0 })
          .animation({ duration: this.animEnabled ? 220 : 0, curve: Curve.EaseOut })
        Text(this.composeSending ? '发布中' : '发布').fontSize(15).fontColor(this.onAccent())
          .fontWeight(FontWeight.Medium).maxLines(1).opacity(this.screen === 'compose' ? 1 : 0)
          .animation({ duration: this.animEnabled ? 250 : 0, curve: Curve.EaseOut })
      }.width('100%')
    }
    .accessibilityText(this.screen === 'compose' ? '发布' : '发布动态')
    .width(this.screen === 'compose' ? 82 : 46).height(this.screen === 'compose' ? 44 : 46)
    .padding(0).borderRadius(23).backgroundColor(this.accentBg())
    .position({ x: this.screen === 'compose' ? '96%' : '50%', y: this.screen === 'compose' ? '0%' : '100%' })
    .translate({ x: this.screen === 'compose' ? -82 : -23,
      y: this.screen === 'compose' ? this.statusInset + 10 : -this.gestureInset - 59 + (this.barHidden ? 104 + this.gestureInset : 0) })
    .opacity(this.screen === 'main' && this.barHidden ? 0 : 1)
    .animation({ duration: this.animEnabled ? 380 : 0, curve: Curve.FastOutSlowIn })
    .enabled(!this.composeSending && (this.screen === 'compose' || !this.barHidden))
    .zIndex(34)
    .onClick(() => {
      if (this.screen === 'compose') { this.submitPost(); }
      else if (this.screen === 'main') { this.openCompose(); }
    })
    .shadow({ radius: 10, color: this.accentShadow(), offsetY: 3 })
  }

  @Builder
  FeedHeader() {
    // 关注页顶部只保留好友状态玻璃条：内容居中；点击状态时整块玻璃面板原位放大为状态界面
    Scroll() {
      Row({ space: 8 }) {
        this.StoryOwnItem()
        ForEach(this.storyGroups, (group: StoryGroupUi) => {
          this.StoryGroupItem(group)
        }, (group: StoryGroupUi) => JSON.stringify([group.userId, group.authorName, group.avatarUrl, group.latestAt, group.stories.length]))
        if (this.storiesLoading && this.storyGroups.length === 0) {
          LoadingProgress()
            .width(18)
            .height(18)
            .color(this.tc('#888888'))
            .margin({ left: 2, right: 4 })
        } else if (this.storiesLoaded && this.storyGroups.length === 0) {
          Text('暂无好友状态')
            .fontSize(11)
            .fontColor(this.tc('#888888'))
            .maxLines(2)
            .width(74)
            .margin({ left: 2, right: 4 })
        }
      }
      .height('100%')
      .constraintSize({ minWidth: '100%' })
      .padding({ left: 10, right: 10 })
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .width('92%')
    .height(72)
    .margin({ left: '4%', top: 10 })
    .borderRadius(28)
    .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
    .backgroundEffect(this.navigationGlass())
        .systemMaterial(this.surfaceMaterial(this.darkNow()))
    .linearGradient({
      angle: 180,
      colors: this.hasGlass
        ? [['#00000000', 0.0], ['#00000000', 1.0]]
        : (this.darkNow()
          ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
          : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
    })
    .border({ width: 1.5, color: this.hasGlass ? (this.darkNow() ? '#40FFFFFF' : '#A6FFFFFF') : this.barBorder() })
    .shadow({ radius: 12, color: this.darkNow() ? '#73000000' : '#40101828', offsetY: 10 })
    .geometryTransition('story_panel')
    .transition(TransitionEffect.IDENTITY)
    .zIndex(2)
  }

  @Builder
  StoryAvatar(url: string, name: string, size: number) {
    if (url !== '') {
      Image(url)
        .width(size)
        .height(size)
        .borderRadius(size / 2)
        .objectFit(ImageFit.Cover)
    } else {
      Text(name.length > 0 ? name.substring(0, 1) : '?')
        .width(size)
        .height(size)
        .borderRadius(size / 2)
        .backgroundColor(this.accentBg())
        .fontColor(this.onAccent())
        .fontSize(size / 2)
        .textAlign(TextAlign.Center)
    }
  }

  @Builder
  StoryOwnItem() {
    Column() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Stack({ alignContent: Alignment.Center }) {
          Stack({ alignContent: Alignment.Center }) {
            ForEach([this.profile.avatarUrl], (url: string) => {
              this.StoryAvatar(url, this.profile.screenName === '' ? '我' : this.profile.screenName, 31)
            }, (url: string) => 'own_' + url)
          }
          .width(37)
          .height(37)
          .borderRadius(18.5)
          .backgroundColor(this.pc('#FFFFFF', '#1C1C1E'))
          .border({ width: 1.5, color: this.pc('#E6E8EC', '#3A3A3C') })
        }
        .width(41)
        .height(41)
        Stack() {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(9)
            .fontColor([this.isYellow() ? '#111111' : this.onAccent()])
            .fontWeight(FontWeight.Bold)
        }
        .width(16)
        .height(16)
        .borderRadius(8)
        .backgroundColor(this.isYellow() ? '#FFD60A' : this.accentBg())
        .border({ width: 1.5, color: this.pc('#FFFFFF', '#1C1C1E') })
      }
      .width(41)
      .height(41)
      Text('我的状态')
        .fontSize(9)
        .fontColor(this.tc('#555555'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width(46)
        .textAlign(TextAlign.Center)
        .margin({ top: 2 })
    }
    .width(50)
    .height(62)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      this.pickStoryPhoto();
    })
  }

  @Builder
  StoryGroupItem(group: StoryGroupUi) {
    if (this.storyOpen && this.storyViewerUserId === group.userId) {
      // 展开期间源头像用等高占位，关闭时共享元素从全屏收回这个位置
      Row() {
      }
      .width(50)
      .height(62)
    } else {
      Column() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Stack({ alignContent: Alignment.Center }) {
          Stack({ alignContent: Alignment.Center }) {
            this.StoryAvatar(group.avatarUrl, group.authorName, 31)
          }
          .width(37)
          .height(37)
          .borderRadius(18.5)
          .backgroundColor(this.pc('#FFFFFF', '#1C1C1E'))
          .border({ width: 1.5, color: this.pc('#FFFFFF', '#1C1C1E') })
        }
        .width(43)
        .height(43)
        .borderRadius(21.5)
        .linearGradient({
          angle: 135,
          colors: this.isYellow()
            ? [['#FFD60A', 0.0], ['#FF9F0A', 0.45], ['#FF4D8D', 1.0]]
            : [[this.accentInk(), 0.0], [this.accentInk(), 0.45], [this.accentCoral(), 1.0]]
        })
        if (group.stories.length > 1) {
          Text(String(group.stories.length)).fontSize(10).fontWeight(FontWeight.Medium)
            .height(16).constraintSize({ minWidth: 16, maxWidth: 30 }).maxLines(1)
            .padding({ left: 3, right: 3 }).textAlign(TextAlign.Center)
            .fontColor(this.onAccent()).backgroundColor(this.accentBg()).borderRadius(8)
            .border({ width: 1, color: this.cardBg() })
        }
      }.width(46).height(44).clip(true)
        Text(group.authorName === '' ? '即友' : group.authorName)
          .fontSize(9)
          .fontColor(this.tc('#555555'))
          .fontWeight(group.unread ? FontWeight.Medium : FontWeight.Normal)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width(46)
          .textAlign(TextAlign.Center)
          .margin({ top: 2 })
      }
      .width(50)
      .height(62)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .onClick(() => {
        this.openStoryGroup(group);
      })
    }
  }

  @Builder
  FeedView() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.feedError !== '') {
        Column() {
          Text(this.feedError).fontSize(13).fontColor(this.tc('#D93025'))
          Text('点击重试').fontSize(13).fontColor(this.accentInk()).margin({ top: 8 }).onClick(() => {
            this.loadFeed(true);
          })
        }
        .width('100%')
        .height('100%').padding({ left: 24, right: 24, top: this.showStories ? 86 : 0 })
        .justifyContent(FlexAlign.Center)
      } else if (this.feed.length === 0 && this.feedLoading) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), moving: this.animEnabled, dark: this.darkNow() })
          Text('正在加载关注动态…').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 8 })
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.showStories ? 86 : 0 })
        .justifyContent(FlexAlign.Center)
      } else if (this.feed.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), dark: this.darkNow() })
          Text('还没有动态').fontSize(14).fontColor(this.tc('#888888'))
          Text('点击底栏中间的「＋」，或到「发现」里看看').fontSize(12).fontColor(this.tc('#666666')).margin({ top: 8 })
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.showStories ? 86 : 0 })
        .justifyContent(FlexAlign.Center)
      } else {
        Refresh({ refreshing: $$this.feedRefreshing }) {
        List({ space: 10, scroller: this.feedScroller }) {
          if (this.showStories) {
            ListItem() { Row().width('100%').height(90) }
          }
          LazyForEach(this.feedSource, (item: PostUi) => {
            ListItem() {
              this.PostCard(item, 'feed')
            }
          }, (item: PostUi) => 'feed_' + this.feedSource.key(item.id))
          ListItem() {
            this.FeedFooter()
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: 12, right: 12, top: this.showStories ? 0 : 10 })
          .contentStartOffset(this.statusInset)
          .contentEndOffset(104 + this.gestureInset)
        .edgeEffect(EdgeEffect.None)
        .cachedCount(2)
        .onDidScroll((offset: number) => { if (this.showStories) { this.trackFeed(offset); } })
        .onReachStart(() => { this.resetFeedHeader(); })

        .onScrollStart(() => { this.barScrolling(0, true); })
        .onScrollStop(() => { this.barScrolling(0, false); })
        .onReachEnd(() => {
          if (this.activeTab === 0 && !this.feedLoading && !this.feedMoreFailed && this.feedHasMore && this.feed.length > 0) {
            this.loadFeed(false);
          }
        })
        }
        .refreshOffset(64 + this.statusInset)
        .onRefreshing(() => { this.refreshHome(); })
      }
      if (this.showStories) {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.storyOpen) {
          Row() {
          }
          .width('92%')
          .height(72)
          .margin({ left: '4%', top: 10 })
          .borderRadius(28)
        } else {
          this.FeedHeader()
        }
      }
      .width('100%')
      .height(90)
        .translate({ y: this.headerCollapsed || this.feedRefreshing ? -108 : this.statusInset })
      .opacity(this.headerCollapsed || this.feedRefreshing ? 0 : 1)
      .animation({ duration: this.animEnabled ? 160 : 0, curve: Curve.FastOutSlowIn })
      .hitTestBehavior(this.headerCollapsed || this.feedRefreshing ? HitTestMode.None : HitTestMode.Transparent)
      .zIndex(3)
      }
    }
    .width('100%')
    .height('100%')
    .transition(this.tabTransition())
  }
  @Builder
  FeedFooter() {
    Row() {
      if (this.feedLoading) {
        LoadingProgress().width(20).height(20)
        Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
      } else if (this.feedMoreFailed) {
        Text('加载失败，点击重试').fontSize(13).fontColor(this.accentInk()).padding(10)
          .onClick(() => { this.loadFeed(false); })
      } else if (this.feedHasMore) {
        Text('上滑加载更多').fontSize(12).fontColor(this.tc('#AAAAAA'))
      } else {
        Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: 12, bottom: 16 })
  }

  // 统一吐司提示：用 UIContext 的 PromptAction（旧 promptAction.showToast 已废弃），并捕获异常
  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (err) {
      // 忽略弹窗异常
    }
  }
  @Builder
  Glyph(icon: Resource, size: number, color: string) {
    SymbolGlyph(icon)
      .fontSize(size)
      .fontColor([color])
      .fontWeight(FontWeight.Medium)
  }

  // 系统线条图标：heart / heart_fill / comment / repost / home / search / bell / user
  @Builder
  LineIcon(kind: string, size: number, color: string) {
    if (kind === 'heart') {
      this.Glyph($r('sys.symbol.heart'), size, color)
    } else if (kind === 'heart_fill') {
      this.Glyph($r('sys.symbol.heart_fill'), size, color)
    } else if (kind === 'comment') {
      this.Glyph($r('sys.symbol.message'), size, color)
    } else if (kind === 'repost') {
      this.Glyph($r('sys.symbol.arrowshape_turn_up_right'), size, color)
    } else if (kind === 'home') {
      this.Glyph($r('sys.symbol.house'), size, color)
    } else if (kind === 'search') {
      this.Glyph($r('sys.symbol.magnifyingglass'), size, color)
    } else if (kind === 'bell') {
      this.Glyph($r('sys.symbol.bell'), size, color)
    } else {
      this.Glyph($r('sys.symbol.person'), size, color)
    }
  }

  @Builder
  UserAvatar(url: string, name: string, size: number) {
    if (url !== '') {
      Image(url)
        .width(size)
        .height(size)
        .borderRadius(size / 2)
        .objectFit(ImageFit.Cover)
        .border({ width: 1.5, color: this.cardBorder() })
    } else {
      Text(name.length > 0 ? name.substring(0, 1) : '?')
        .width(size)
        .height(size)
        .borderRadius(size / 2)
        .backgroundColor(this.accentBg())
        .fontColor(this.onAccent())
        .fontSize(size / 2)
        .textAlign(TextAlign.Center)
    }
  }

  private imgKey(scope: string, id: string, index: number): string {
    return 'p_' + scope + '_' + id + '_' + index;
  }

  // 单图：按原图比例展示，限制最大高度，不再强制裁成小方块
  private singleImgRatio(aspect: number): number {
    if (aspect > 0) {
      if (aspect < 0.45) { return 0.45; }
      if (aspect > 2.4) { return 2.4; }
      return aspect;
    }
    return 4 / 3;
  }

  private singleImgW(aspect: number, scope: string): number {
    const width = Math.max(1, this.pageWidth - 60);
    const ratio = this.singleImgRatio(aspect);
    const small = scope === 'reply' || scope === 'comment';
    const cap = small ? 124 : (scope === 'detail' ? 300 : 218);
    const share = small ? 0.48 : (scope === 'detail' ? 0.94 : (ratio > 1.1 ? 0.78 : 0.62));
    return Math.max(1, Math.round(Math.min(width * share, cap * ratio, scope === 'detail' ? 440 : 268)));
  }

  private singleImgH(aspect: number, scope: string): number {
    return Math.max(1, Math.round(this.singleImgW(aspect, scope) / this.singleImgRatio(aspect)));
  }

  private gridCols(count: number): number {
    if (count === 2 || count === 4) {
      return 2;
    }
    return 3;
  }

  private gridCellWidth(count: number): string {
    return this.gridCols(count) === 2 ? '48.5%' : '32%';
  }

  private gridCellRight(count: number, index: number): string {
    const cols: number = this.gridCols(count);
    if (index % cols === cols - 1) {
      return '0%';
    }
    return cols === 2 ? '3%' : '2%';
  }

  @Builder
  ImageGrid(urls: string[], aspects: number[], itemId: string, scope: string, thumbnails: string[] = []) {
    if (urls.length === 1) {
      Stack() {

        Image(thumbnails[0] || urls[0])
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .borderRadius(10)
          .id(this.imgKey(scope, itemId, 0))
          .priorityGesture(LongPressGesture({ duration: 400 }).onAction(() => { this.confirmPhotoSave(urls[0]); }))
          .onClick(() => {
            this.openFromThumb(urls[0], this.imgKey(scope, itemId, 0), urls, 0, scope + '_' + itemId, thumbnails);
          })

      }
      .width(this.singleImgW(aspects.length > 0 ? aspects[0] : 0, scope))
      .height(this.singleImgH(aspects.length > 0 ? aspects[0] : 0, scope))
      .backgroundColor(this.pc('#EDEEF2', '#2C2C2E'))
      .borderRadius(10)
      .clip(true)
      .margin({ top: 8 })
    } else {
      // 2 张等宽双列；3 张三列等宽；4 张 2×2 放大四宫格；5 张 3+2；6–9 张三列网格
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(urls, (url: string, index: number) => {
          Stack() {

            Image(thumbnails[index] || url)
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Cover)
              .borderRadius(8)
              .id(this.imgKey(scope, itemId, index))
              .priorityGesture(LongPressGesture({ duration: 400 }).onAction(() => { this.confirmPhotoSave(url); }))
              .onClick(() => {
                this.openFromThumb(url, this.imgKey(scope, itemId, index), urls, index, scope + '_' + itemId, thumbnails);
              })

          }
          .width(this.gridCellWidth(urls.length))
          .aspectRatio(1)
          .backgroundColor(this.pc('#EDEEF2', '#2C2C2E'))
          .borderRadius(8)
          .margin({ right: this.gridCellRight(urls.length, index), bottom: 6 })
        }, (url: string, index: number) => itemId + '_img_' + index)
      }
      .margin({ top: 4 })
    }
  }

  private async saveSearches(words: string[]): Promise<void> {
    const store = this.composePrefs;
    if (!store) { return; }
    this.recentSearches = words;
    try {
      store.putSync('searches_v1', JSON.stringify(words));
      await store.flush();
    } catch (_) {
      if (store === this.composePrefs) { this.toast('搜索历史未能保存'); }
    }
  }

  private isSaved(id: string): boolean {
    return this.bookmarks.some((p: PostUi) => p.id === id);
  }

  private bookmarkPhotos(item: PostUi): string[] {
    if (item.savedPreviewUrls !== undefined) { return item.savedPreviewUrls; }
    const result: string[] = [];
    const images = item.imageUrls ?? [];
    const thumbs = item.thumbnailUrls ?? [];
    const urls = images.map((url: string, index: number) =>
      thumbs[index] && thumbs[index].length <= 1024 && isWebAddress(thumbs[index]) ? thumbs[index] : url);
    for (const url of urls.concat(item.targetThumbnailUrls ?? item.targetImageUrls ?? [])) {
      if (url && url.length <= 1024 && isWebAddress(url) && !result.includes(url)) { result.push(url); }
      if (result.length === 3) { break; }
    }
    return result;
  }

  // 仅在旧记录出现在视口中时补图。账号切换或取消收藏后丢弃迟到的响应。
  private async fillSavedPhotos(item: PostUi): Promise<void> {
    if ((item.savedPreviewUrls !== undefined && item.avatarUrl) || this.fetchingSaved.has(item.id)) { return; }
    const epoch = this.sessionEpoch;
    this.fetchingSaved.add(item.id);
    try {
      let post = this.findPostById(item.id);
      if (!post && !this.offline && item.type === 'ORIGINAL_POST') {
        post = await JikeApi.get().getPostDetail(item.id);
      }
      if (!post || post.id !== item.id || this.sessionEpoch !== epoch || this.bookmarkWriting) { return; }
      const updated = copyPost(item);
      updated.savedPreviewUrls = item.savedPreviewUrls ?? this.bookmarkPhotos(post);
      updated.avatarUrl = item.avatarUrl || post.avatarUrl || '';
      this.bookmarks = this.bookmarks.map((row: PostUi) =>
        row.id === item.id && row.avatarUrl === item.avatarUrl && row.savedPreviewUrls === item.savedPreviewUrls ? updated : row);
    } catch (_) {
      // 保留旧摘要，详情不可用时不阻塞其它收藏。
    } finally {
      if (this.sessionEpoch === epoch) { this.fetchingSaved.delete(item.id); }
    }
  }

  private async toggleBookmark(item: PostUi): Promise<void> {
    if (this.bookmarkWriting || !item.id) { return; }
    const store = this.composePrefs;
    if (!store) { this.toast('账号数据尚未就绪'); return; }
    const remove = this.isSaved(item.id);
    const next = this.bookmarks.filter((p: PostUi) => p.id !== item.id);
    if (!remove) {
      if (next.length >= 100) { this.toast('已达到 100 条收藏上限'); return; }
      const saved = copyPost(item);
      saved.savedPreviewUrls = this.bookmarkPhotos(item);
      next.unshift(saved);
    }
    this.bookmarkWriting = true;
    try {
      const entries = next.map((p: PostUi) => {
        const row = [p.id, p.type, p.authorName.slice(0, 48), (p.content || '').slice(0, 120),
          (p.targetContent || '').slice(0, 120), (p.linkTitle || '').slice(0, 80)];
        const avatar = p.avatarUrl && p.avatarUrl.length <= 1024 && isWebAddress(p.avatarUrl) ? p.avatarUrl : '';
        return JSON.stringify(p.savedPreviewUrls === undefined ? row : row.concat(['v3', avatar], p.savedPreviewUrls));
      });
      if (entries.length > 0) { store.putSync('bookmarks_v1', entries); }
      else { store.deleteSync('bookmarks_v1'); }
      await store.flush();
      if (store !== this.composePrefs) { return; }
      this.bookmarks = next;
      this.toast(remove ? '已取消收藏' : '已加入收藏');
    } catch (_) {
      if (store === this.composePrefs) { this.toast('收藏保存失败'); }
    } finally {
      if (store === this.composePrefs) { this.bookmarkWriting = false; }
    }
  }

  private webAddress(item: PostUi): string {
    return 'https://web.okjike.com/' + (item.type === 'REPOST' ? 'repost/' : 'originalPost/') + encodeURIComponent(item.id);
  }

  private async copyText(value: string): Promise<void> {
    if (!value) { return; }
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, value));
      this.toast('已复制');
    } catch (_) { this.toast('复制失败'); }
  }

  private viewRepost(id: string, saved?: PostUi): void {
    const item = this.findPostById(id) ?? saved;
    if (item) { this.openDetail(item, 'repost'); return; }
    const post = emptyPostUi();
    post.id = id;
    post.type = 'REPOST';
    post.content = '暂未加载转发正文，可查看评论';
    this.openDetail(post, 'repost', true);
  }

  private openSharedLink(address: string): void {
    if (!address) { this.toast('没有可用的分享链接'); return; }
    if (/^https?:\/\/(?:web\.)?okjike\.com(?:[/?#]|$)/i.test(address)) {
      const match = /^https?:\/\/(?:web\.)?okjike\.com\/(originalPost|user|topic|repost)\/([a-z0-9_-]+)\/?(?:[?#].*)?$/i.exec(address);
      if (!match) { this.toast('暂不支持此链接'); return; }
      const type = match[1].toLowerCase();
      if (type === 'originalpost') { this.openDetailById(match[2]); }
      else if (type === 'user') { this.openUser(match[2], '用户主页'); }
      else if (type === 'topic') { this.openTopic(match[2], '圈子'); }
      else { this.viewRepost(match[2]); }
      return;
    }
    this.openWeb(address);
  }
  private openWeb(address: string): void {
    if (!isWebAddress(address)) { this.toast('链接无效'); return; }
    this.blurInput();
    this.browserAddress = address;
  }

  private browserBack(): void {
    try {
      if (this.browserController && this.browserController.accessBackward()) {
        this.browserController.backward();
        return;
      }
    } catch (_) {}
    this.closeBrowser();
  }

  private closeBrowser(): void {
    this.browserAddress = '';
    this.browserController = null;
  }

  private clearVideoTimer(): void {
    if (this.videoTimer !== -1) { clearTimeout(this.videoTimer); }
    this.videoTimer = -1;
  }

  private closeVideo(): void {
    this.clearVideoTimer();
    this.videoRequest++;
    const active = this.videoOpen;
    this.videoOpen = false;
    if (active && this.chromeWindow) { this.updateSystemBars(); }
    this.videoSource = '';
    this.videoPostId = '';
    this.videoQueue = [];
    this.videoTried.clear();
    this.videoCover = '';
    this.videoError = '';
    this.videoReady = false;
  }

  private async previewVideo(item: PostUi): Promise<void> {
    if (this.videoOpen) { return; }
    this.videoPostId = item.type === 'REPOST' ? (item.targetId || item.id) : item.id;
    this.videoQueue = item.videoSources?.slice() ?? (item.videoUrl ? [item.videoUrl] : []);
    this.videoTried = new Set<string>();
    this.videoRefreshed = false;
    this.videoCover = item.videoCover || '';
    this.videoOpen = true;
    this.updateSystemBars();
    await this.nextVideoSource();
  }

  private async nextVideoSource(timeout: boolean = false): Promise<void> {
    if (!this.videoOpen) { return; }
    this.clearVideoTimer();
    const seq = ++this.videoRequest;
    this.videoReady = false;
    this.videoError = '';
    this.videoSource = '';
    this.videoQueue = this.videoQueue.filter((url: string) => isWebAddress(url) && !this.videoTried.has(url));
    if (!this.videoQueue.length && (this.videoRefreshed || !this.videoPostId)) {
      this.videoError = timeout ? '视频加载超时' : (this.videoTried.size ? '当前视频源无法播放' : '暂未提供可播放的视频地址');
      return;
    }
    this.videoTimer = setTimeout(() => {
      if (seq !== this.videoRequest || !this.videoOpen || this.videoReady || this.videoError) { return; }
      this.videoTimer = -1;
      this.nextVideoSource(true);
    }, 15000);
    if (this.videoQueue.length) {
      const next = this.videoQueue.shift() || '';
      this.videoTried.add(next);
      this.videoSource = next;
      return;
    }
    this.videoRefreshed = true;
    try {
      const fresh = await JikeApi.get().getPostDetail(this.videoPostId);
      if (seq !== this.videoRequest || !this.videoOpen) { return; }
      if (fresh.id === this.videoPostId) {
        this.videoCover = fresh.videoCover || this.videoCover;
        this.videoQueue = fresh.videoSources?.slice() ?? (fresh.videoUrl ? [fresh.videoUrl] : []);
      }
      await this.nextVideoSource(timeout);
    } catch (_) {
      if (seq === this.videoRequest) { this.clearVideoTimer(); this.videoError = '获取视频失败，请检查网络'; }
    }
  }

  private retryVideo(): void {
    this.videoQueue = Array.from(this.videoTried);
    this.videoTried.clear();
    this.videoRefreshed = false;
    this.nextVideoSource();
  }

  @Builder
  VideoPreview() {
    Column() {
      Row() {
        Button('关闭').fontSize(15).backgroundColor('#303036').fontColor(Color.White)
          .onClick(() => { this.closeVideo(); })
        Blank()
        Text('视频预览').fontColor(Color.White).fontSize(16).fontWeight(FontWeight.Medium)
        Blank()
        Blank().width(64)
      }.width('100%').padding(12)
      Stack() {
        if (this.videoSource && !this.videoError) {
          ForEach([this.videoRequest], (generation: number) => {
            Video({ src: this.videoSource, previewUri: this.videoCover })
              .width('100%').height('100%').objectFit(ImageFit.Contain)
              .autoPlay(true).controls(true).muted(false)
              .onPrepared(() => {
                if (generation === this.videoRequest && this.videoOpen) {
                  this.clearVideoTimer();
                  this.videoReady = true;
                }
              })
              .onError(() => {
                if (generation === this.videoRequest && this.videoOpen) { this.nextVideoSource(); }
              })
          }, (generation: number) => String(generation))
        } else if (this.videoCover) {
          Image(this.videoCover).objectFit(ImageFit.Contain).width('100%').height('100%')
        }
        if (this.videoError) {
          Column({ space: 12 }) {
            Text(this.videoError).fontColor(Color.White).fontSize(14)
            Row({ space: 10 }) {
              Button('重试').onClick(() => { this.retryVideo(); })
              if (this.videoPostId) {
                Button('打开原帖播放').onClick(() => {
                  const address = 'https://m.okjike.com/originalPosts/' + encodeURIComponent(this.videoPostId);
                  this.closeVideo();
                  this.openWeb(address);
                })
              }
            }
          }.backgroundColor('#D0151515').padding(16).borderRadius(16)
        } else if (!this.videoReady) {
          LoadingProgress().width(32).height(32).color(Color.White).hitTestBehavior(HitTestMode.None)
        }
      }.width('100%').layoutWeight(1)
    }.width('100%').height('100%').backgroundColor(Color.Black).zIndex(60)
      .transition(this.scaleTransition(0.97))
  }

  @Builder
  VideoCard(item: PostUi) {
    if (item.hasVideo) {
      Stack({ alignContent: Alignment.Center }) {
        if (item.videoCover) {
          Image(item.videoCover).width('100%').height('100%').objectFit(ImageFit.Cover)
        }
        Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.play_fill')).fontSize(15).fontColor([Color.White])
            Text('预览视频').fontColor(Color.White).fontSize(14)
          }
          .padding({ left: 16, right: 16, top: 10, bottom: 10 }).backgroundColor('#A6000000').borderRadius(20)
      }.width('100%').aspectRatio(16 / 9).constraintSize({ maxHeight: 224 }).margin({ top: 8 })
        .clip(true).borderRadius(12).backgroundColor('#202425')
        .onClick(() => { this.previewVideo(item); })
    }
  }

  private linkBlue(): string {
    return this.pc('#1261C6', '#80B6FF');
  }

  private postBody(item: PostUi, quoted: boolean): CompactBody {
    const shared = item.targetLinkUrl && item.targetLinkUrl === item.linkUrl;
    const address = quoted ? item.targetLinkUrl : (shared ? '' : item.linkUrl);
    const title = quoted ? item.targetLinkTitle : (shared ? '' : item.linkTitle);
    const raw = mentionText(quoted ? item.targetContent : item.content, quoted ? item.targetMentions : item.mentions);
    const body = compactBody(raw, address, title, item.videoUrl);
    body.mentions = quoted ? item.targetMentions : item.mentions;
    for (const link of body.links) {
      if (link.address === address) {
        link.cover = quoted ? item.targetLinkImage : item.linkImage;
        link.source = quoted ? item.targetLinkSource : item.linkSource;
      }
    }
    return body;
  }

  // 仅在含提及的正文可见时补头像，同一账号合并请求，切换账号后丢弃旧响应。
  private queueMentionFaces(people?: MentionRef[]): void {
    if (!people || this.offline) { return; }
    for (const p of people) {
      const id = p.username;
      if (!id || p.avatar || this.mentionFaces.has(id) || this.fetchingFaces.has(id) ||
        this.mentionQueue.includes(id) || this.mentionQueue.length >= 40) { continue; }
      this.mentionQueue.push(id);
    }
    this.loadMentionFaces();
  }

  private loadMentionFaces(): void {
    const epoch = this.sessionEpoch;
    while (this.mentionQueue.length && this.fetchingFaces.size < 3) {
      const username = this.mentionQueue.shift() || '';
      if (!username) { continue; }
      this.fetchingFaces.add(username);
      JikeApi.get().getProfile(username).then((u: UserUi) => {
        if (epoch !== this.sessionEpoch || (u.username !== username && u.id !== username)) { return; }
        if (this.mentionFaces.size >= 150) { this.mentionFaces.clear(); }
        this.mentionFaces.set(username, u.avatarUrl);
      }).catch(() => {}).finally(() => {
        if (epoch !== this.sessionEpoch) { return; }
        this.fetchingFaces.delete(username);
        this.loadMentionFaces();
      });
    }
  }

  private async visitMention(piece: TextPiece, area?: Area): Promise<void> {
    let name = piece.value.slice(1);
    let username = piece.username;
    let photo = piece.avatar || this.mentionFaces.get(username) || '';
    const token = ++this.mentionSeq;
    const epoch = this.sessionEpoch;
    const story = this.storyOpen;
    const screen = this.screen;
    const detail = this.detail.id;
    const current = (): boolean => token === this.mentionSeq && epoch === this.sessionEpoch && screen === this.screen &&
      story === this.storyOpen && detail === this.detail.id;
    if (!username) {
      let users: UserUi[] = [];
      try { users = await JikeApi.get().searchMentionUsers(name); } catch (_) {}
      if (!current()) { return; }
      if (!users.length) {
        try { users = (await JikeApi.get().search(name)).users; }
        catch (_) { if (current()) { this.toast('暂时无法查询该用户'); } return; }
      }
      if (!current()) { return; }
      const seen = new Set<string>();
      const unique: UserUi[] = [];
      for (const u of users) {
        const id = u.username || u.id;
        if (id && !seen.has(id)) { unique.push(u); seen.add(id); }
      }
      const exact = unique.filter((u: UserUi) => u.screenName === name || u.username === name);
      const choices = exact.length ? exact : unique;
      if (!choices.length) { this.toast('未找到对应账号，可能已更名'); return; }
      let index = 0;
      if (exact.length !== 1) {
        try {
          const buttons: promptAction.ActionMenuOptions = {
            title: '请选择要查看的账号',
            buttons: [{ text: choices[0].screenName + '  @' + (choices[0].username || choices[0].id), color: this.accentInk() }]
          };
          for (let i = 1; i < Math.min(6, choices.length); i++) {
            const u = choices[i];
            buttons.buttons.push({ text: u.screenName + '  @' + (u.username || u.id), color: this.accentInk() });
          }
          const answer = await this.getUIContext().getPromptAction().showActionMenu(buttons);
          index = answer.index;
        } catch (_) { return; }
      }
      if (!current() || !choices[index] || index < 0) { return; }
      username = choices[index].username || choices[index].id;
      name = choices[index].screenName;
      photo = choices[index].avatarUrl;
    }
    if (story) { this.openUserFromStory(username, name, photo, area); }
    else { this.openUser(username, name, photo, area); }
  }

  @Builder
  MentionChip(piece: TextPiece) {
    ContainerSpan() {
      Span('\u2002').onClick(() => { this.visitMention(piece); })
      if (piece.avatar || this.mentionFaces.get(piece.username)) {
        ImageSpan(piece.avatar || this.mentionFaces.get(piece.username) || '').width(18).height(18).objectFit(ImageFit.Cover).borderRadius(9)
          .verticalAlign(ImageSpanAlignment.CENTER).onClick((e: ClickEvent) => { this.visitMention(piece, e.target.area); })
      } else {
        Span(Array.from(piece.value.slice(1))[0] || '友').fontSize(11).fontWeight(FontWeight.Bold)
          .fontColor(this.accentInk()).onClick(() => { this.visitMention(piece); })
      }
      Span('\u00A0' + piece.value + '\u2002').fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(this.accentInk()).onClick(() => { this.visitMention(piece); })
    }.textBackgroundStyle({ color: this.accentSoftBg(), radius: 12 })
  }

  @Builder
  CommentText(c: CommentUi, reply: boolean = false) {
    Text() {
      if (reply) {
        Span(c.authorName + (c.authorUsername && c.authorUsername === this.detail.authorUsername ? ' · 作者' : '') + '  ')
          .fontColor(this.accentInk()).fontWeight(FontWeight.Medium)
          .onClick(() => { this.openUser(c.authorUsername, c.authorName); })
      }
      ForEach(commentPieces(compactBody(mentionText(c.content, c.mentions), c.linkUrl, c.linkTitle).text, c.mentions), (piece: TextPiece) => {
        if (piece.mention) {
          this.MentionChip(piece)
        } else if (piece.gap) {
          Span('\n')
          Span('\u200B\n').fontSize(5).lineHeight(6)
        } else {
          Span(piece.value)
        }
      }, (piece: TextPiece, i: number) => JSON.stringify([i, piece.value, piece.username, piece.avatar]))
    }.fontSize(reply ? 14 : 15).lineHeight(reply ? 22 : 24).width('100%')
      .textAlign(TextAlign.JUSTIFY).wordBreak(WordBreak.BREAK_WORD)
      .fontColor(this.tc(reply ? '#444444' : '#111111')).copyOption(CopyOptions.LocalDevice)
      .onVisibleAreaChange([0], (shown: boolean) => { if (shown) { this.queueMentionFaces(c.mentions); } })
      .onClick(() => { if (reply) { this.replyTo(c); } })
    this.CompactText(compactBody(mentionText(c.content, c.mentions), c.linkUrl, c.linkTitle), true, true, true)
  }

  @Builder
  CompactText(body: CompactBody, quoted: boolean, expanded: boolean, comment: boolean = false) {
    if (body.text && !comment) {
      Text() {
        ForEach(commentPieces(body.text, body.mentions), (piece: TextPiece) => {
          if (piece.mention) {
            this.MentionChip(piece)
          } else if (piece.gap) {
            Span('\n')
            Span('\u200B\n').fontSize(5).lineHeight(6)
          } else {
            Span(piece.value)
          }
        }, (piece: TextPiece, i: number) => JSON.stringify([i, piece.value, piece.username, piece.avatar]))
      }.fontSize(quoted ? (expanded ? 14 : 13) : 16)
        .width('100%').textAlign(TextAlign.JUSTIFY).wordBreak(WordBreak.BREAK_WORD)
        .lineHeight(quoted ? 21 : 24).margin({ top: quoted ? 4 : 8 }).constraintSize({ maxWidth: '100%' })
        .maxLines(expanded ? 10000 : (quoted ? 4 : 10)).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(this.tc(quoted && !expanded ? '#555555' : '#111111'))
        .copyOption(expanded ? CopyOptions.LocalDevice : CopyOptions.None)
        .onVisibleAreaChange([0], (shown: boolean) => { if (shown) { this.queueMentionFaces(body.mentions); } })
    }
    ForEach(body.links, (link: WebLink) => {
      if (!comment || mediaSite(link.address)) {
        SharedPreview({ link: link, ink: this.linkBlue(), muted: this.tc('#777777'), tileColor: this.pc('#F1F4F7', '#292D32') })
          .width('100%').margin({ top: 8 }).accessibilityText('链接 ' + link.label)
          .onClick(() => { this.openSharedLink(link.address); })
          .bindContextMenu(this.LinkOptions(link.address), ResponseType.LongPress)
      } else {
        Text(link.label).fontSize(14).lineHeight(22).fontWeight(FontWeight.Medium).fontColor(this.linkBlue())
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '100%' })
          .onClick(() => { this.openSharedLink(link.address); })
          .bindContextMenu(this.LinkOptions(link.address), ResponseType.LongPress)
      }
    }, (link: WebLink) => JSON.stringify(link))
  }

  @Builder
  LinkOptions(address: string) {
    Menu() {
      MenuItem({ content: '复制链接' }).onClick(() => { this.copyText(address); })
    }
  }

  @Builder
  CopyPostMenu(item: PostUi) {
    Menu() {
      MenuItem({ content: '复制链接' }).onClick(() => { this.copyText(this.webAddress(item)); })
      if (item.content) {
        MenuItem({ content: '复制正文' }).onClick(() => { this.copyText(item.content); })
      }
    }
  }

  @Builder
  BookmarkButton(item: PostUi) {
    Button({ type: ButtonType.Circle, stateEffect: true }) {
      SymbolGlyph(this.isSaved(item.id) ? $r('sys.symbol.bookmark_fill') : $r('sys.symbol.bookmark'))
        .fontSize(20).fontWeight(FontWeight.Medium)
        .fontColor([this.isSaved(item.id) ? this.accentInk() : this.tc('#888888')])
    }.width(42).height(42).padding(0).backgroundColor(Color.Transparent)
      .accessibilityText(this.isSaved(item.id) ? '取消收藏' : '收藏')
      .enabled(item.id !== '').onClick(() => { this.toggleBookmark(item); })
  }

  @Builder
  InteractionBar(item: PostUi, scope: string, detail: boolean) {
    Row() {
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 5 }) {
          SymbolGlyph(item.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
            .fontSize(20).fontColor([item.liked ? this.accentCoralInk() : this.tc('#888888')])
          Text(String(item.likeCount)).fontSize(13).maxLines(1)
            .fontColor(item.liked ? this.accentCoralInk() : this.tc('#888888'))
        }
      }.height(42).layoutWeight(1).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText((item.liked ? '取消点赞 ' : '点赞 ') + item.likeCount)
        .onClick(() => {
          if (detail) { this.toggleLike(); } else { this.toggleLikeItem(item); }
        })
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 5 }) {
          this.LineIcon('comment', 20, this.tc('#888888'))
          Text(String(item.commentCount)).fontSize(13).maxLines(1).fontColor(this.tc('#888888'))
        }
      }.height(42).layoutWeight(1).padding(0).backgroundColor(Color.Transparent)
        .geometryTransition(detail ? '' : 'comment_bubble_' + scope + '_' + item.id)
        .accessibilityText('查看评论 ' + item.commentCount)
        .onClick(() => {
          if (detail) { this.jumpRequested = true; this.jumpToComments(); }
          else { this.openDetail(item, scope, true); }
        })
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 5 }) {
          this.LineIcon('repost', 20, this.tc('#888888'))
          Text(String(item.repostCount)).fontSize(13).maxLines(1).fontColor(this.tc('#888888'))
        }
      }.height(42).layoutWeight(1).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText('转发 ' + item.repostCount).onClick(() => { this.openRepost(item); })
      Row() {
        this.BookmarkButton(item)
      }.layoutWeight(1).justifyContent(FlexAlign.Center)
    }.width('100%').margin({ top: 6 })
  }

  @Builder
  PostTopic(id: string, name: string) {
    if (id && name) {
      Button({ type: ButtonType.Normal }) {
        Row({ space: 6 }) {
          Text('#').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.accentInk())
          Text(name).fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.accentInk())
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '80%' })
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(11).fontColor([this.accentInk()])
        }
      }.height(34).padding({ left: 12, right: 10 }).borderRadius(12).backgroundColor(this.accentSoftBg())
        .margin({ top: 9 }).accessibilityText('打开话题 ' + name)
        .onClick(() => { this.openTopic(id, name); })
    }
  }

  @Builder
  OriginalHeader(item: PostUi) {
    Row({ space: 7 }) {
      Stack() { this.UserAvatar(item.targetAvatarUrl || '', item.targetAuthorName || '即友', 24) }
        .onClick((e: ClickEvent) => { this.openUser(item.targetAuthorUsername || '', item.targetAuthorName, item.targetAvatarUrl || '', e.target.area); })
      Text(item.targetAuthorName || '即友').fontSize(13).fontWeight(FontWeight.Medium)
        .fontColor(this.tc('#111111')).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('原动态 ›').fontSize(12).fontColor(this.accentInk())
    }.width('100%')
  }

  @Builder
  OriginalStats(item: PostUi) {
    Row({ space: 16 }) {
      if (item.targetLikeCount !== undefined) { Text('赞 ' + item.targetLikeCount).fontSize(12).fontColor(this.tc('#777777')) }
      if (item.targetCommentCount !== undefined) { Text('评论 ' + item.targetCommentCount).fontSize(12).fontColor(this.tc('#777777')) }
      if (item.targetRepostCount !== undefined) { Text('转发 ' + item.targetRepostCount).fontSize(12).fontColor(this.tc('#777777')) }
    }.margin({ top: 7 })
  }

  @Builder
  PostCard(item: PostUi, scope: string) {
    if (this.screen === 'detail' && this.detailSourceScope === scope && this.detailPostId === item.id && this.detailSourceHeight > 0) {
      // 源卡片离场期间用等高占位，列表布局与滚动位置保持不变
      Column() {
      }
      .width('100%')
      .height(this.detailSourceHeight)
    } else {
      Column() {
      Row() {
        Stack() {
          this.UserAvatar(item.avatarUrl, item.authorName, 36)
        }
        .onClick((event: ClickEvent) => {
          this.openUser(item.authorUsername, item.authorName, item.avatarUrl, event.target.area);
        })
        Column() {
          Text(item.authorName === '' ? '即友' : item.authorName)
            .fontSize(15).fontWeight(FontWeight.Bold).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontColor(this.tc('#111111'))
            .onClick(() => {
              this.openUser(item.authorUsername, item.authorName);
            })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 8 })
        .layoutWeight(1)
        if (item.pinned) {
          Text('置顶')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accentInk())
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .borderRadius(8)
            .backgroundColor(this.accentSoftBg())
            .margin({ right: 6 })
        }
        Text(item.timeText).fontSize(12).fontColor(this.tc('#999999'))
      }
      .width('100%')

      if (item.targetId && item.targetId !== item.id && item.content) {
        Column() {
          this.CompactText(this.postBody(item, false), false, false)
        }.alignItems(HorizontalAlign.Start).onClick(() => { this.openDetail(item, scope); })
      } else {
        this.CompactText(this.postBody(item, false), false, false)
      }

      this.PostTopic(item.topicId, item.topicName)
      if (item.imageUrls.length > 0) {
        this.ImageGrid(item.imageUrls, item.imageAspects, item.id, scope, item.thumbnailUrls ?? [])
      }

      if (item.targetId || item.targetContent !== '' || item.targetAuthorName !== '') {
        Column() {
          this.OriginalHeader(item)
          this.CompactText(this.postBody(item, true), true, false)
          this.PostTopic(item.targetTopicId || '', item.targetTopicName || '')
          this.OriginalStats(item)
        }
        .width('100%').padding(10).margin({ top: 8 }).backgroundColor(this.pc('#F4F4F6', '#2C2C2E')).borderRadius(8)
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          if (item.targetId && item.targetId !== item.id) { this.openOriginal(item); }
          else { this.openDetail(item, scope); }
        })
      }

      this.VideoCard(item)

      this.InteractionBar(item, scope, false)
    }
    .width('100%')
    .padding(12)
    .backgroundColor(this.cardBg())
    .backgroundBlurStyle(this.cardBlur())
    .border({ width: 0, color: this.cardBorder() })
    .borderRadius(14)
    .shadow({ radius: 6, color: this.cardShadow(), offsetY: 2 })
    .alignItems(HorizontalAlign.Start)
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
        const h = this.areaNumber(size.height ?? 0);
        if (h > 0) { this.postCardHeights.set(scope + '_' + item.id, h); }
      })
    // 官方一镜到底共享元素：与详情页根容器绑定同一 id
    .bindContextMenu(this.CopyPostMenu(item), ResponseType.LongPress)
    .geometryTransition('post_hero_' + scope + '_' + item.id)
    .transition(TransitionEffect.IDENTITY)
    .onClick(() => {
      if (item.targetId && item.targetId !== item.id) { this.openOriginal(item); }
      else { this.openDetail(item, scope); }
    })
    }
  }

  @Builder
  CommentSort(story: boolean) {
    Row({ space: 2 }) {
      ForEach(['TIME', 'LIKES'], (order: string) => {
        Button(order === 'TIME' ? '最新' : '最赞', { type: ButtonType.Capsule })
          .fontSize(13).fontWeight(FontWeight.Medium).height(32).width(52).padding(0)
          .fontColor((story ? this.storyOrder : this.detailOrder) === order ? this.accentInk() : this.tc('#666666'))
          .backgroundColor((story ? this.storyOrder : this.detailOrder) === order ? this.cardBg() : Color.Transparent)
          .accessibilityText((order === 'TIME' ? '按时间从新到旧' : '按点赞数从高到低') +
            ((story ? this.storyOrder : this.detailOrder) === order ? '，已选中' : ''))
          .onClick(() => { this.selectCommentOrder(order, story); })
      }, (order: string) => order)
    }.padding(3).borderRadius(19).backgroundColor(this.pc('#F1F3F5', '#303433'))
  }

  @Builder
  CommentRow(c: CommentUi) {
    Row({ space: 11 }) {
      Stack() { this.UserAvatar(c.authorAvatar, c.authorName, 36) }
        .accessibilityText('用户主页')
        .onClick((e: ClickEvent) => { this.openUser(c.authorUsername, c.authorName, c.authorAvatar, e.target.area); })
      Column() {
        Row({ space: 6 }) {
          Text(c.authorName || '即友').fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor(this.tc('#555555')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: '78%' })
            .onClick(() => { this.openUser(c.authorUsername, c.authorName); })
          if (c.authorUsername && c.authorUsername === this.detail.authorUsername) {
            Text('作者').fontSize(11).fontColor(this.accentInk())
              .padding({ left: 6, right: 6, top: 2, bottom: 2 }).borderRadius(6).backgroundColor(this.accentSoftBg())
          }
        }.width('100%')
        if (c.content) {
          this.CommentText(c)
        }
        if (c.imageUrls.length > 0) {
          this.ImageGrid(c.imageUrls, [], c.id, 'comment')
        }
        Row({ space: 8 }) {
          if (c.timeText) {
            Text(c.timeText).fontSize(12).fontColor(this.tc('#888888')).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '46%' })
          }
          Button('回复').fontSize(13).fontColor(this.tc('#666666')).height(36)
            .padding({ left: 4, right: 4 }).backgroundColor(Color.Transparent)
            .onClick(() => { this.replyTo(c); })
          Blank()
          Button({ type: ButtonType.Capsule }) {
            Row({ space: 5 }) {
              this.LineIcon(c.liked ? 'heart_fill' : 'heart', 17, c.liked ? this.accentCoralInk() : this.tc('#888888'))
              if (c.likeCount > 0) {
                Text(String(c.likeCount)).fontSize(13).fontColor(c.liked ? this.accentCoralInk() : this.tc('#666666'))
              }
            }
          }.height(38).constraintSize({ minWidth: 38 }).padding({ left: 6, right: 5 })
            .backgroundColor(Color.Transparent).accessibilityText((c.liked ? '取消点赞 ' : '点赞 ') + c.likeCount)
            .onClick(() => { this.toggleCommentLike(c.id); })
        }.width('100%').margin({ top: 3 })
        if (c.replies.length > 0) {
          Column({ space: 10 }) {
            ForEach(c.replies, (reply: CommentUi) => {
              this.CommentText(reply, true)
              if (reply.imageUrls.length > 0) {
                this.ImageGrid(reply.imageUrls, [], reply.id, 'reply')
              }
            }, (reply: CommentUi) => reply.id)
          }.padding(12).width('100%').margin({ top: 3, bottom: 6 }).borderRadius(12)
            .backgroundColor(this.pc('#F5F6F8', '#2C2C2E'))
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding({ top: 16, bottom: 9 }).alignItems(VerticalAlign.Top)
      .border({ width: { bottom: 0.5 }, color: this.pc('#ECEFF0', '#35393A') })
      .onClick(() => { this.replyTo(c); })
  }

  @Builder
  DetailView() {
    Column() {
      // 顶部只保留独立圆形返回按钮（「动态详情」标题板块已移除）
      Row() {
        this.GlassButton($r('sys.symbol.chevron_left'), '返回', () => { this.handleScreenBack(); })
        Blank()
      }
      .width('92%')
      .margin({ top: 10, bottom: 6 })
      if (!this.detailExists) {
        Column() {
          LoadingProgress().width(32).height(32)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll(this.detailScroller) {
          Column() {
            Column() {
              Row() {
                Stack() {
                  // 原帖和作者资料可能晚于首帧返回，按作者数据更新头像。
                  ForEach([this.detail], (author: PostUi) => {
                    this.UserAvatar(author.avatarUrl, author.authorName, 40)
                  }, (author: PostUi) => JSON.stringify([author.id, author.authorName, author.avatarUrl]))
                }
                .onClick((event: ClickEvent) => {
                  this.openUser(this.detail.authorUsername, this.detail.authorName, this.detail.avatarUrl, event.target.area);
                })
                Column() {
                  Text(this.detail.authorName).fontSize(16).fontWeight(FontWeight.Bold)
                    .fontColor(this.tc('#111111'))
                    .onClick(() => {
                      this.openUser(this.detail.authorUsername, this.detail.authorName);
                    })
                }
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 10 })
                .layoutWeight(1)
                if (this.detail.pinned) {
                  Text('置顶')
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.accentInk())
                    .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                    .borderRadius(8)
                    .backgroundColor(this.accentSoftBg())
                    .margin({ right: 6 })
                }
                Text(this.detail.timeText).fontSize(12).fontColor(this.tc('#999999'))
                .onClick(() => {
                  const time = Date.parse(this.detail.createdAt);
                  if (!isNaN(time)) { this.toast(new Date(time).toLocaleString()); }
                })
              }
              .width('100%')

              if (this.detailUnavailable) {
                Text('动态详情暂不可用，点此重试').fontSize(13).fontColor(this.accentInk()).padding(10)
                  .onClick(() => {
                    if (this.detailLoading) { return; }
                    this.detailLoading = true;
                    this.loadDetail(this.detailReqSeq, this.detailComments.length > 0);
                  })
              }
              ForEach([this.detail], (post: PostUi) => {
                this.CompactText(this.postBody(post, false), false, true)
                this.PostTopic(post.topicId, post.topicName)
                this.VideoCard(post)
                if (post.imageUrls.length > 0) {
                  this.ImageGrid(post.imageUrls, post.imageAspects, 'detail_' + post.id, 'detail', post.thumbnailUrls ?? [])
                }
              }, (post: PostUi) => JSON.stringify([post.id, post.content, post.mentions, post.topicId, post.topicName, post.linkTitle, post.linkUrl,
                post.targetLinkUrl, post.hasVideo, post.videoUrl, post.videoCover, post.imageUrls, post.thumbnailUrls, post.imageAspects]))

              if (this.detail.targetId || this.detail.targetImageUrls.length > 0 || this.detail.targetContent !== '' || this.detail.targetAuthorName !== '') {
                Column() {
                  this.OriginalHeader(this.detail)
                  ForEach([this.postBody(this.detail, true)], (body: CompactBody) => {
                    this.CompactText(body, true, true)
                  }, (body: CompactBody) => JSON.stringify(body))
                  this.PostTopic(this.detail.targetTopicId || '', this.detail.targetTopicName || '')
                  if (this.detail.targetImageUrls.length > 0) {
                    Flex({ wrap: FlexWrap.Wrap }) {
                      ForEach(this.detail.targetImageUrls, (url: string, index: number) => {
                        Stack() {

                          Image(url)
                            .width('100%')
                            .height('100%')
                            .objectFit(ImageFit.Cover)
                            .borderRadius(6)
                            .id(this.imgKey('quoted', this.detail.id, index))
                            .priorityGesture(LongPressGesture({ duration: 400 }).onAction(() => { this.confirmPhotoSave(url); }))
                            .onClick(() => {
                              this.openFromThumb(url, this.imgKey('quoted', this.detail.id, index),
                                this.detail.targetImageUrls, index, 'quoted_' + this.detail.id);
                            })
                        }

                        .width(84)
                        .height(84)
                        .margin(4)
                      }, (url: string, index: number) => 'dt_' + url + '_' + index)
                    }
                    .margin({ top: 6 })
                  }
                  this.OriginalStats(this.detail)
                }
                .width('100%').padding(12).margin({ top: 10 }).backgroundColor(this.pc('#F1F1F3', '#2C2C2E')).borderRadius(8)
                .alignItems(HorizontalAlign.Start)
                .onClick(() => { this.openOriginal(this.detail); })
              }

              ForEach([this.detail], (post: PostUi) => {
                this.InteractionBar(post, 'detail', true)
              }, (post: PostUi) => JSON.stringify([post.id, post.likeCount, post.liked, post.commentCount, post.repostCount,
                post.content, post.avatarUrl]))
            }
            .width('100%').padding(12).backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
            .alignItems(HorizontalAlign.Start)
            .onClick(() => { this.openOriginal(this.detail); })
            .bindContextMenu(this.CopyPostMenu(this.detail), ResponseType.LongPress)
              .border({ width: 0, color: this.cardBorder() }).borderRadius(14).shadow({ radius: 6, color: this.cardShadow(), offsetY: 2 })

            Column() {
              Row({ space: 7 }) {
                Text('评论').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
                if (this.detail.commentCount > 0) {
                  Text(String(this.detail.commentCount)).fontSize(14).fontColor(this.tc('#888888'))
                }
                Blank()
                if (this.sortingComments) { LoadingProgress().width(16).height(16) }
                if (this.detailComments.length > 1 || this.detailHasMoreComments) {
                  this.CommentSort(false)
                }
              }.width('100%').margin({ bottom: 4 })
              if (this.detailLoading) {
                Row() {
                  LoadingProgress().width(20).height(20)
                  Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
                }
              } else if (this.detailCommentsError && this.detailComments.length === 0) {
                Column() {
                  Text('评论加载失败，请检查网络').fontSize(13).fontColor(this.tc('#999999'))
                  Text('点击重试').fontSize(13).fontColor(this.accentInk()).margin({ top: 6 })
                    .onClick(() => {
                      if (this.detailLoading) { return; }
                      this.detailLoading = true;
                      const seq = this.detailReqSeq;
                      this.reloadComments().then(() => {
                        if (seq === this.detailReqSeq) { this.detailLoading = false; }
                      });
                    })
                }
                .width('100%')
                .padding(12)
                .alignItems(HorizontalAlign.Start)
              } else if (this.detailComments.length === 0) {
                Text('还没有评论，来抢沙发').fontSize(12).fontColor(this.tc('#999999')).padding(8)
              } else {
                ForEach(this.sortedComments(this.detailComments, this.detailOrder), (c: CommentUi) => {
                  this.CommentRow(c)
                }, (c: CommentUi, i: number) => JSON.stringify([this.commentsSeq, c.id || String(i), c.liked, c.likeCount]))
                if (this.detailHasMoreComments) {
                  Button(this.commentMoreLoading ? '加载评论中…' : '加载更多评论')
                    .fontSize(14).fontColor(this.accentInk()).height(40).margin({ top: 10 })
                    .backgroundColor(this.accentSoftBg()).enabled(!this.commentMoreLoading && !this.sortingComments)
                    .onClick(() => { this.loadMoreComments(); })
                }
              }
            }
            .width('100%')
            .padding({ left: 15, right: 15, top: 14, bottom: 14 })
            .margin({ top: 10, bottom: 12 })
            .backgroundColor(this.cardBg())
            .backgroundBlurStyle(this.cardBlur())
            .border({ width: 0, color: this.cardBorder() })
            .borderRadius(14)
            .shadow({ radius: 6, color: this.cardShadow(), offsetY: 2 })
            .onAreaChange((_old: Area, area: Area) => {
              this.commentAnchor = this.areaNumber(area.position.y ?? 0);
              this.jumpToComments();
            })
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 4 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.TopStart)

        // 写评论与发送固定在页面最下方；点击某条评论后进入回复状态
        Column() {
          if (this.replyTargetId !== '') {
            Row() {
              Text('回复 @' + this.replyTargetName).fontSize(12).fontColor(this.tc('#888888'))
              Blank()
              Text('取消回复').fontSize(12).fontColor(this.accentInk()).onClick(() => {
                this.replyTargetId = '';
                this.replyTargetName = '';
              })
            }
            .width('100%')
            .margin({ bottom: 6 })
          }
          Row() {
            if (this.commentImage !== '') {
              Image(this.commentImage).width(38).height(38).borderRadius(8).objectFit(ImageFit.Cover)
                .margin({ right: 8 }).accessibilityText('移除评论图片')
                .onClick(() => { if (!this.commentSending) { this.commentImage = ''; } })
            } else {
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.plus')).fontSize(20).fontColor([this.accentInk()])
              }.width(38).height(38).padding(0).backgroundColor(this.accentSoftBg()).margin({ right: 8 })
                .accessibilityText('添加评论图片').enabled(!this.commentSending)
                .onClick(() => { this.pickCommentImage(); })
            }
            TextInput({ placeholder: this.replyTargetId !== '' ? '回复 @' + this.replyTargetName + '…' : '写评论…', text: this.commentDraft })
              .id('comment-editor')
              .layoutWeight(1)
              .height(40)
              .maxLength(500)
              .enterKeyType(EnterKeyType.Send)
              .fontColor(this.tc('#111111'))
              .placeholderColor(this.tc('#999999'))
              .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
              .borderRadius(10)
              .onChange((value: string) => {
                this.commentDraft = value;
              })
              .onSubmit(() => {
                this.submitComment();
              })
            Button(this.commentSending ? '发送中' : '发送')
              .height(40)
              .margin({ left: 8 })
              .backgroundColor(this.accentBg())
              .fontColor(this.onAccent())
              .enabled(!this.commentSending && (this.commentDraft.trim() !== '' || this.commentImage !== ''))
              .onClick(() => {
                this.submitComment();
              })
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 24 })
        .backgroundColor(this.pageBg())
        .border({ width: { top: 0.5 }, color: this.pc('#E6E8EC', '#2A2A2E') })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .clip(true)
    // 官方共享元素一镜到底：与来源卡片绑定同一 id，从卡片位置展开到全屏 / 收回原位
    .geometryTransition((this.detailFromComment ? 'comment_bubble_' : 'post_hero_') + this.detailSourceScope + '_' + this.detail.id)
    .transition(TransitionEffect.IDENTITY)
  }

  @Builder
  StorySheetOverlay() {
    Column() {
      Row() {
        Text('评论').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
        Blank()
        if (this.storyCommentsLoading && this.storyComments.length > 0) { LoadingProgress().width(16).height(16) }
        if (this.storyComments.length > 1 || this.storyCommentsHasMore) { this.CommentSort(true) }
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(13).fontColor([this.tc('#111111')])
        }
        .width(32).height(32).padding(0).margin({ left: 10 }).accessibilityText('关闭面板')
        .borderRadius(16)
        .backgroundColor(this.pc('#14000000', '#33FFFFFF'))
        .onClick(() => {
          this.closeStorySheet();
        })
      }
      .width('100%')
      .padding({ left: 16, right: 12, top: 12, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      Divider()
        .color(this.pc('#E5E5EA', '#333336'))
        .strokeWidth(0.6)

        if (this.storyCommentsLoading && !this.storyComments.length) {
          Row() {
            LoadingProgress().width(20).height(20)
            Text('正在加载评论…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
          }
          .width('100%')
          .height(180)
          .justifyContent(FlexAlign.Center)
        } else if (this.storyCommentsError !== '' && !this.storyComments.length) {
          Column() {
            Text(this.storyCommentsError)
              .fontSize(12)
              .fontColor(this.tc('#D93025'))
              .textAlign(TextAlign.Center)
            Text('点击重试')
              .fontSize(12)
              .fontColor(this.accentInk())
              .margin({ top: 8 })
              .onClick(() => {
                this.loadActiveStoryComments();
              })
          }
          .width('100%')
          .height(180)
          .justifyContent(FlexAlign.Center)
          .padding({ left: 20, right: 20 })
        } else if (this.storyComments.length === 0) {
          Column() {
            Text('还没有评论')
              .fontSize(13)
              .fontColor(this.tc('#999999'))
          }
          .width('100%')
          .height(180)
          .justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.sortedComments(this.storyComments, this.storyOrder), (c: CommentUi) => {
              ListItem() {
                Row({ space: 11 }) {
                  Stack() { this.UserAvatar(c.authorAvatar, c.authorName, 36) }
                    .onClick((e: ClickEvent) => { this.openUserFromStory(c.authorUsername, c.authorName, c.authorAvatar, e.target.area); })
                  Column({ space: 6 }) {
                    Text(c.authorName || '即友').fontSize(14).fontWeight(FontWeight.Medium)
                      .fontColor(this.tc('#555555')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    this.CommentText(c)
                    Row() {
                      Text(c.timeText).fontSize(12).fontColor(this.tc('#888888'))
                      Blank()
                      if (c.likeCount > 0) {
                        Text(String(c.likeCount) + ' 赞').fontSize(12).fontColor(this.tc('#888888'))
                      }
                    }.width('100%')
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
                  .alignItems(VerticalAlign.Top)
              }
            }, (c: CommentUi, i: number) => JSON.stringify([c.id || String(i), c.likeCount, c.content]))
            if (this.storyCommentsHasMore) {
              ListItem() {
                Row() {
                  Button(this.storyCommentsLoading ? '加载中…' : (this.storyCommentsError ? '加载失败，点此重试' : '加载更多评论'))
                    .fontSize(13).height(36).fontColor(this.accentInk()).backgroundColor(this.accentSoftBg())
                    .enabled(!this.storyCommentsLoading).onClick(() => { this.loadActiveStoryComments(true); })
                }.width('100%').justifyContent(FlexAlign.Center).padding(8)
              }
            }
          }
          .width('100%')
          .height(268)
          .divider({ strokeWidth: 0.5, color: this.pc('#ECEFF0', '#393B3F'), startMargin: 62, endMargin: 16 })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
    }
    .width('94%')
    .margin({ bottom: 10 })
    .borderRadius(24)
    .backgroundColor(this.pc('#ECF7F7F9', '#EC242426'))
    .backgroundBlurStyle(this.surfaceBlur())
    .systemMaterial(this.surfaceMaterial(this.darkNow(), true))
    .border({ width: 1, color: this.pc('#E5E5EA', '#3A3A3C') })
    .shadow({ radius: 26, color: '#66000000', offsetY: 8 })
    .clip(true)
    .transition(this.panelTransition('31%', '95%'))
  }

  @Builder
  StoryViewer() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%')
        .onClick(() => { this.closeStory(); })
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          // 顶部多段进度条
          Row({ space: 4 }) {
            ForEach(this.storyViewerStories, (item: StoryUi, idx: number) => {
              Row() {
                if (idx <= this.storyIndex) {
                  Row().width('100%').height(3).borderRadius(1.5).backgroundColor(Color.White)
                }
              }
              .layoutWeight(1)
              .height(3)
              .borderRadius(1.5)
              .backgroundColor('#4DFFFFFF')
              .clip(true)
            }, (item: StoryUi, idx: number) => item.id + '_' + idx)
          }
          .width('100%')
          .padding({ left: 4, right: 4, top: 2 })

          // 顶部保留多位好友头像，随时点击切换正在查看的状态
          Scroll() {
            Row({ space: 8 }) {
              ForEach(this.storyGroups, (g: StoryGroupUi) => {
                Column() {
                  Stack({ alignContent: Alignment.Center }) {
                    this.StoryAvatar(g.avatarUrl, g.authorName, 34)
                  }.id('storySource_' + g.userId)
                  .width(42)
                  .height(42)
                  .borderRadius(21)
                  .backgroundColor(this.pc('#FFFFFF', '#2C2C2E'))
                  .border({
                    width: g.userId === this.storyViewerUserId ? 2.5 : 1.5,
                    color: g.userId === this.storyViewerUserId ? this.accentBg() : this.pc('#E1E3E8', '#3A3A3C')
                  })
                  .shadow({ radius: g.userId === this.storyViewerUserId ? 8 : 0, color: this.accentRingShadow(), offsetY: 2 })
                  Text(g.authorName === '' ? '即友' : g.authorName)
                    .fontSize(9)
                    .fontWeight(g.userId === this.storyViewerUserId ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(g.userId === this.storyViewerUserId ? '#FFFFFF' : '#D3D7DE')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width(48)
                    .textAlign(TextAlign.Center)
                    .margin({ top: 2 })
                }
                .width(52)
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .opacity(g.userId === this.storyViewerUserId ? 1 : 0.72)
                .onClick(() => {
                  this.switchStoryGroup(g);
                })
              }, (g: StoryGroupUi) => JSON.stringify([g.userId, g.authorName, g.avatarUrl, g.latestAt, g.stories.length]))
            }
            .constraintSize({ minWidth: '100%' })
            .padding({ left: 8, right: 8, top: 6, bottom: 2 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .width('100%')
          .height(66)

          // 当前状态作者与关闭按钮
          Row() {
            Stack() {
              Stack() {
                ForEach([this.storyViewerAvatar], (url: string) => {
                  this.StoryAvatar(url, this.storyViewerName, 28)
                }, (url: string) => JSON.stringify([this.storyViewerUserId, this.storyViewerName, url]))
              }.width(28).height(28)
                .scale({ x: this.storyAvatarY === 0 ? 1 : 1.22, y: this.storyAvatarY === 0 ? 1 : 1.22 })
                .translate({ x: this.storyAvatarX, y: this.storyAvatarY })
            }.width(28).height(28).id('storyAuthor')
              .onClick((event: ClickEvent) => {
                this.openUserFromStory(this.activeStory().username || this.storyViewerUserId, this.storyViewerName,
                  this.storyViewerAvatar, event.target.area);
              })
            Column() {
              Text(this.storyViewerName === '' ? '即友' : this.storyViewerName)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.activeStory().timeText !== '') {
                Text(this.activeStory().timeText)
                  .fontSize(11)
                  .fontColor('#D0D4DC')
                  .margin({ top: 1 })
              }
            }
            .layoutWeight(1)
            .margin({ left: 8 })
            .alignItems(HorizontalAlign.Start)
            Text(String(this.storyIndex + 1) + '/' + String(this.storyViewerStories.length))
              .fontSize(11)
              .fontColor('#D3D7DE')
              .margin({ right: 8 })
            Button({ type: ButtonType.Circle }) {
              SymbolGlyph($r('sys.symbol.xmark')).fontSize(15).fontColor(['#FFFFFF'])
                .fontWeight(FontWeight.Medium)
            }
            .width(36).height(36).padding(0).accessibilityText('关闭状态')
            .borderRadius(18)
            .backgroundColor('#33FFFFFF')
            .onClick(() => {
              this.closeStory();
            })
          }
          .width('100%')
          .padding({ left: 8, right: 4, top: 4, bottom: 6 })
          .alignItems(VerticalAlign.Center)

        // 同一好友的状态按原有顺序翻页。左右轻点和横滑使用同一个下标。
        Swiper() {
          ForEach(this.storyViewerStories, (story: StoryUi, idx: number) => {
            Stack() {
              Image(story.imageUrl)
                .width('100%').height('100%').objectFit(ImageFit.Contain)
                .gesture(GestureGroup(GestureMode.Exclusive,
                  TapGesture({ count: 2 }).onAction(() => {
                    if (idx === this.storyIndex && !this.activeStory().liked) { this.toggleStoryLike(); }
                  }),
                  TapGesture().onAction((event: GestureEvent) => {
                    if (idx !== this.storyIndex || !event.fingerList.length) { return; }
                    const w = this.areaNumber(event.target.area.width);
                    if (event.fingerList[0].localX < w / 2) { this.prevStory(); }
                    else { this.nextStory(); }
                  })
                ))
            }.width('100%').height('100%')
          }, (story: StoryUi, idx: number) => story.id + '_' + idx)
        }
        .index(this.storyIndex).loop(false).indicator(false).cachedCount(1)
        .disableSwipe(this.storyViewerStories.length < 2)
        .duration(this.animEnabled ? 200 : 0)
        .onChange((idx: number) => {
          if (this.storyOpen && this.storySheetMode === '' && this.storyIndex !== idx) { this.changeStory(idx); }
        })
          .width('100%')
          .layoutWeight(1)
          .backgroundColor('#111111')
          .borderRadius(18)
          .clip(true)
          .margin({ top: 2 })

          if (this.activeStory().text !== '') {
            Text(this.activeStory().text)
              .fontSize(13)
              .lineHeight(19)
              .fontColor('#FFFFFF')
              .padding({ left: 14, right: 14, top: 7, bottom: 7 })
              .backgroundColor('#99000000')
              .borderRadius(14)
              .margin({ top: 8 })
              .constraintSize({ maxWidth: '92%' })
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .textAlign(TextAlign.Center)
          }

          // 状态互动
          Row({ space: 8 }) {
            Row({ space: 5 }) {
              ForEach(this.storyViewerStories.slice(this.storyIndex, this.storyIndex + 1), (current: StoryUi) => {
                SymbolGlyph(current.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
                  .fontSize(20).fontColor([current.liked ? '#FF375F' : '#FFFFFF'])
                Text(String(current.likeCount)).fontSize(13).fontWeight(FontWeight.Medium)
                  .fontColor(current.liked ? '#FF375F' : '#FFFFFF')
              }, (current: StoryUi) => JSON.stringify([current.id, current.liked, current.likeCount]))
            }
            .height(38)
            .padding({ left: 13, right: 13 })
            .borderRadius(19)
            .backgroundColor('#33FFFFFF')
            .opacity(this.storyLikeBusy ? 0.55 : 1)
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.toggleStoryLike();
            })

            Row({ space: 5 }) {
              this.LineIcon('comment', 18, '#FFFFFF')
              Text(String(this.activeStory().commentCount))
                .fontSize(13)
                .fontColor('#FFFFFF')
            }
            .height(38)
            .padding({ left: 13, right: 13 })
            .borderRadius(19)
            .backgroundColor('#33FFFFFF')
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.openStorySheet();
            })

            Blank()

            if (this.activeStory().viewerCount > 0) {
              Text(String(this.activeStory().viewerCount) + ' 浏览')
                .fontSize(11)
                .fontColor('#D0D4DC')
            }
          }
          .width('100%')
          .height(44)
          .margin({ top: 8 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#DC101216')
        .padding({ left: 12, right: 12, top: 12, bottom: 12 })
        .alignItems(HorizontalAlign.Center)

        if (this.storySheetMode !== '') {
          Stack({ alignContent: Alignment.Bottom }) {
            this.StorySheetOverlay()
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('94%')
      .height('94%')
      .borderRadius(32)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
      .backgroundBlurStyle(this.surfaceBlur())
      .systemMaterial(this.surfaceMaterial(this.darkNow(), true))
      .border({ width: 1.5, color: this.hasGlass ? (this.darkNow() ? '#40FFFFFF' : '#A6FFFFFF') : this.barBorder() })
      .shadow({ radius: 32, color: this.darkNow() ? '#73000000' : '#40101828', offsetY: 10 })
      .clip(true)
      // 与关注页头部玻璃板块共用 geometryTransition：点击头像时整块面板从原位放大，返回时缩回原位
      .geometryTransition('story_panel')
      .transition(TransitionEffect.IDENTITY)
      .onTouch((event: TouchEvent) => {
        event.stopPropagation();
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pc('#33000000', '#66000000'))
    .zIndex(10)
    .onTouch((event: TouchEvent) => {
      event.stopPropagation();
    })
  }
  @Builder
  StoryComposeView() {
    Column() {
      Row() {
        Button({ type: ButtonType.Capsule }) {
          Text('取消')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.tc('#111111'))
        }
        .height(44)
        .padding({ left: 18, right: 18 })
        .borderRadius(22)
        .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
        .backgroundBlurStyle(this.surfaceBlur())

        .border({ width: 1.5, color: this.hasGlass ? (this.darkNow() ? '#40FFFFFF' : '#A6FFFFFF') : this.barBorder() })
        .shadow({ radius: 22, color: this.darkNow() ? '#73000000' : '#30101828', offsetY: 8 })
        .systemMaterial(this.surfaceMaterial(this.darkNow()))
        .onClick(() => {
          this.cancelStoryCompose();
        })

        Blank()

        Row() {
          if (this.storyPublishing) {
            LoadingProgress()
              .width(16)
              .height(16)
              .color(this.onAccent())
              .margin({ right: 6 })
          }
          Text(this.storyPublishing ? '发布中…' : '发布状态')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.onAccent())
        }
        .height(44)
        .padding({ left: 20, right: 20 })
        .borderRadius(22)
        .backgroundColor(this.accentBg())
        .opacity(this.storyPublishing ? 0.7 : 1)
        .onClick(() => {
          this.submitStory();
        })
      }
      .width('92%')
      .margin({ top: 10, bottom: 8 })

      Scroll() {
        Column() {
          Image(this.storyComposeUri)
            .width('100%')
            .height(300)
            .objectFit(ImageFit.Contain)
            .borderRadius(18)
            .backgroundColor('#111111')
          TextInput({ placeholder: '添加文字（可选，最多 140 字）', text: this.storyComposeText })
            .maxLength(140)
            .enabled(!this.storyPublishing)
            .fontSize(14)
            .fontColor(this.tc('#111111'))
            .placeholderColor(this.tc('#999999'))
            .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
            .borderRadius(12)
            .height(44)
            .margin({ top: 12 })
            .onChange((value: string) => {
              this.storyComposeText = value;
            })
        }
        .width('100%')
        .height('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 24 })
        .justifyContent(FlexAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.slideYTransition())
    .zIndex(12)
    .onTouch((event: TouchEvent) => {
      event.stopPropagation();
    })
  }

  @Builder
  RepostView() {
    Column() {
      Scroll() {
        Column() {
          // 原动态内容（已移除顶部标题/返回板块，内容从页面上方直接开始）
          Column() {
            Row() {
              this.UserAvatar(this.repostTarget.avatarUrl, this.repostTarget.authorName, 34)
              Column() {
                Text(this.repostTarget.authorName === '' ? '即友' : this.repostTarget.authorName)
                  .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                if (this.repostTarget.topicName !== '') {
                  Text('#' + this.repostTarget.topicName).fontSize(12).fontColor(this.accentInk()).margin({ top: 2 })
                }
              }
              .layoutWeight(1)
              .margin({ left: 8 })
              .alignItems(HorizontalAlign.Start)
              Text(this.repostTarget.timeText).fontSize(11).fontColor(this.tc('#999999')).margin({ left: 8 })
            }
            .width('100%')

            if (this.repostTarget.content !== '') {
              Text(this.repostTarget.content)
                .fontSize(14).lineHeight(21).fontColor(this.tc('#111111')).margin({ top: 8 }).width('100%')
                .maxLines(5).textOverflow({ overflow: TextOverflow.Ellipsis })
            }

            if (this.repostTarget.imageUrls.length > 0) {
              Row({ space: 6 }) {
                ForEach(this.repostTarget.imageUrls.slice(0, 3), (url: string, idx: number) => {
                  Image(url)
                    .width(72)
                    .height(72)
                    .borderRadius(8)
                    .objectFit(ImageFit.Cover)
                }, (url: string, idx: number) => 'rp_' + url + '_' + idx)
              }
              .width('100%')
              .margin({ top: 8 })
            }

            if (this.repostTarget.targetContent !== '' || this.repostTarget.targetAuthorName !== '') {
              Column() {
                this.OriginalHeader(this.repostTarget)
                this.OriginalStats(this.repostTarget)
                if (this.repostTarget.targetContent !== '') {
                  Text(this.repostTarget.targetContent)
                    .fontSize(13).lineHeight(19).fontColor(this.tc('#555555')).margin({ top: 4 }).width('100%')
                    .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .width('100%')
              .padding(10)
              .margin({ top: 8 })
              .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
              .borderRadius(8)
              .alignItems(HorizontalAlign.Start)
            }
          }
          .width('100%')
          .padding(14)
          .margin({ top: 10 })
          .backgroundColor(this.cardBg())
          .backgroundBlurStyle(this.cardBlur())

          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(16)
          .shadow({ radius: 24, color: this.cardShadow(), offsetY: 8 })
          .alignItems(HorizontalAlign.Start)

          // 配文输入框紧挨着放在原动态内容下方
          Column() {
            TextArea({ placeholder: '说说你的看法…（可不填）', text: this.repostText })
            .enabled(!this.repostSending)
              .width('100%')
              .height(140)
              .maxLength(2000)
              .fontSize(15)
              .fontColor(this.tc('#111111'))
              .placeholderColor(this.tc('#999999'))
              .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
              .borderRadius(10)
              .onChange((value: string) => {
                this.repostText = value;
              })
            Row() {
              Blank()
              Text(this.repostText.length + ' / 2000')
                .fontSize(11).fontColor(this.tc('#999999'))
            }
            .width('100%')
            .margin({ top: 4 })
          }
          .width('100%')
          .padding(14)
          .margin({ top: 8 })
          .backgroundColor(this.cardBg())
          .backgroundBlurStyle(this.cardBlur())

          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(16)
          .shadow({ radius: 24, color: this.cardShadow(), offsetY: 8 })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 16 })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .edgeEffect(EdgeEffect.Spring)

      // 底部只保留「取消 / 转发」，返回功能已由取消替代
      Row({ space: 10 }) {
        Button('取消')
          .layoutWeight(1)
          .height(44)
          .fontSize(15)
          .backgroundColor(this.pc('#F1F2F4', '#2C2C2E'))
          .fontColor(this.tc('#111111'))
          .borderRadius(22)
          .enabled(!this.repostSending)
          .onClick(() => {
            this.cancelRepost();
          })
        Button(this.repostSending ? '转发中…' : '转发')
          .layoutWeight(1)
          .height(44)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(this.accentBg())
          .fontColor(this.onAccent())
          .borderRadius(22)
          .enabled(!this.repostSending)
          .onClick(() => {
            this.submitRepost();
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 24 })
      .backgroundColor(this.pageBg())
      .border({ width: { top: 0.5 }, color: this.pc('#E6E8EC', '#2A2A2E') })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.panelTransition('61%', '84%'))
  }
  @Builder
  ComposeView() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        Row() {
          // 取消按钮独立成块
          Button({ type: ButtonType.Capsule }) {
            Text('取消')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.tc('#111111'))
          }
          .height(44)
          .padding({ left: 18, right: 18 })
          .borderRadius(22)
          .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
          .backgroundBlurStyle(this.surfaceBlur())
          .border({ width: 1.5, color: this.hasGlass ? (this.darkNow() ? '#40FFFFFF' : '#A6FFFFFF') : this.barBorder() })
          .shadow({ radius: 22, color: this.darkNow() ? '#73000000' : '#30101828', offsetY: 8 })
          .systemMaterial(this.surfaceMaterial(this.darkNow()))
          .onClick(() => {
            this.handleScreenBack();
          })

          Blank()

          Text('发布动态').fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))

          Blank()

          Row().width(82).height(44)
        }
        .width('92%')
        .margin({ top: 10, bottom: 6 })
        .alignItems(VerticalAlign.Center)
        // 用 Scroll 包住表单：键盘弹起、可视区域变矮时仍可上下滚动
        Scroll() {
          Column() {
            Column() {
              TextArea({ placeholder: '分享此刻的想法…', text: this.composeText })
                .width('100%')
                .height(150)
                .maxLength(2000)
                .fontSize(16)
                .fontColor(this.tc('#111111'))
                .placeholderColor(this.tc('#999999'))
                .backgroundColor(Color.Transparent)
                .borderRadius(0)
                .onChange((value: string) => {
                  this.composeText = value;
                  this.saveComposeDraft();
                })
              Row() {
                Blank()
                Text(this.composeText.length + ' / 2000')
                  .fontSize(11).fontColor(this.tc('#999999'))
              }
              .width('100%')

              // 已选图片九宫格预览 + 添加图片入口
              if (this.composeImages.length > 0) {
                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(this.composeImages, (uri: string, index: number) => {
                    Stack({ alignContent: Alignment.TopEnd }) {
                      Image(uri)
                        .id(this.imgKey('compose', 'draft', index))
                        .width('100%')
                        .height('100%')
                        .objectFit(ImageFit.Cover)
                        .borderRadius(8)
                        .onClick(() => {
                          this.blurInput();
                          this.openFromThumb(uri, this.imgKey('compose', 'draft', index),
                            this.composeImages, index, 'compose_draft');
                        })
                      Button({ type: ButtonType.Circle }) {
                        SymbolGlyph($r('sys.symbol.xmark')).fontSize(12).fontColor([Color.White])
                      }.width(26).height(26).padding(0).accessibilityText('移除图片')
                        .backgroundColor('#99000000')
                        .borderRadius(10)
                        .margin({ top: 3, right: 3 })
                        .onClick(() => {
                          this.removeComposeImage(index);
                        })
                    }
                    .width('31.5%')
                    .aspectRatio(1)
                    .margin({ right: index % 3 === 2 ? '0%' : '2.75%', bottom: 6 })
                  }, (uri: string, index: number) => uri + '_' + index)
                }
                .width('100%')
                .margin({ top: 8 })
              }

              // 添加图片按钮
              if (this.composeImages.length < 9) {
                Flex({ wrap: FlexWrap.Wrap }) {
                  Column() {
                    SymbolGlyph($r('sys.symbol.plus'))
                      .fontSize(22)
                      .fontColor([this.tc('#888888')])
                    Text(this.composeImages.length === 0 ? '添加图片' : '继续添加')
                      .fontSize(11)
                      .fontColor(this.tc('#888888'))
                      .margin({ top: 4 })
                  }
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                  .width(this.composeImages.length === 0 ? 92 : 76)
                  .height(this.composeImages.length === 0 ? 92 : 76)
                  .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
                  .borderRadius(10)
                  .onClick(() => {
                    this.pickComposeImages();
                  })
                  Text('最多 9 张，可左右滑动查看大图')
                    .fontSize(11)
                    .fontColor(this.tc('#999999'))
                    .margin({ left: 10, top: 6 })
                }
                .width('100%')
                .margin({ top: 4 })
              }

              Divider().strokeWidth(0.5).color(this.pc('#EEEEEE', '#3A3A3C')).margin({ top: 10, bottom: 10 })

              // 圈子选择：不再要求用户手填圈子 ID
              Row() {
                if (this.composeTopicName !== '') {
                  Row({ space: 4 }) {
                    Text('#' + this.composeTopicName)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.accentInk())
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .constraintSize({ maxWidth: 180 })
                    Button({ type: ButtonType.Circle }) {
                      SymbolGlyph($r('sys.symbol.xmark')).fontSize(12).fontColor([this.accentInk()])
                    }.width(26).height(26).padding(0).backgroundColor(Color.Transparent).accessibilityText('清除圈子')
                      .onClick(() => {
                        this.clearComposeTopic();
                      })
                  }
                  .padding({ left: 12, right: 10, top: 7, bottom: 7 })
                  .borderRadius(16)
                  .backgroundColor(this.accentSoftBg())
                  .id('changeTopic')
                  .onClick(() => {
                    this.openTopicPicker();
                  })
                } else {
                  Row({ space: 5 }) {
                    Text('#')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.tc('#111111'))
                    Text('选择圈子')
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.tc('#111111'))
                  }
                  .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                  .borderRadius(16)
                  .backgroundColor(this.pc('#F1F2F4', '#252528'))
                  .id('chooseTopic')
                  .onClick(() => {
                    this.openTopicPicker();
                  })
                }
                Blank()
                Text('图片 ' + this.composeImages.length + ' / 9')
                  .fontSize(12)
                  .fontColor(this.tc('#999999'))
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              // 最近使用过的圈子：直接放在「选择圈子」下方作为参考，点一下即可选中
              if (this.recentTopics.length > 0) {
                Row({ space: 8 }) {
                  Text('最近使用')
                    .fontSize(11)
                    .fontColor(this.tc('#999999'))
                  Scroll() {
                    Row({ space: 8 }) {
                      ForEach(this.recentTopics.slice(0, 8), (t: TopicUi) => {
                        Text('#' + t.content)
                          .fontSize(12)
                          .fontWeight(t.id === this.composeTopicId ? FontWeight.Medium : FontWeight.Normal)
                          .fontColor(t.id === this.composeTopicId ? this.accentInk() : this.tc('#333333'))
                          .padding({ left: 11, right: 11, top: 6, bottom: 6 })
                          .borderRadius(14)
                          .backgroundColor(t.id === this.composeTopicId ? this.accentSoftBg() : this.pc('#F1F2F4', '#252528'))
                          .maxLines(1)
                          .onClick(() => {
                            this.selectComposeTopic(t.id, t.content);
                          })
                      }, (t: TopicUi) => 'compose_recent_' + t.id)
                    }
                  }
                  .scrollable(ScrollDirection.Horizontal)
                  .scrollBar(BarState.Off)
                  .edgeEffect(EdgeEffect.Spring)
                  .layoutWeight(1)
                  .height(30)
                }
                .width('100%')
                .margin({ top: 10 })
                .alignItems(VerticalAlign.Center)
              }

              Text(this.composeTopicName !== '' ? '发布后会同步到「' + this.composeTopicName + '」圈子' : '不选圈子时，动态发布到个人主页')
                .fontSize(11)
                .fontColor(this.tc('#999999'))
                .margin({ top: 8 })
                .width('100%')
            }
            .width('100%')
            .padding(14)
            .margin({ top: 8 })
            .backgroundColor(this.cardBg())
            .backgroundBlurStyle(this.cardBlur())
            .border({ width: 0, color: this.cardBorder() })
            .borderRadius(14)
            .shadow({ radius: 6, color: this.cardShadow(), offsetY: 2 })
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 4, bottom: 24 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .enabled(!this.composeSending)
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')


    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.panelTransition('50%', '97%'))
  }

  @Builder
  DiscoverSearchButton() {
    Stack() {
      Button({ type: ButtonType.Circle, stateEffect: true }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass')).fontSize(24).fontWeight(FontWeight.Medium)
          .fontColor([this.isYellow() ? '#111111' : this.onAccent()])
      }.width(56).height(56).padding(0)
        .backgroundColor(this.isYellow() ? '#F5FFD60A' : '#F5' + this.accentBg().slice(1))
        .accessibilityText('搜索动态、用户和圈子')
        .onTouch((event: TouchEvent) => {
          if (event.type === TouchType.Down) { this.searchPressed = true; }
          if (event.type === TouchType.Up || event.type === TouchType.Cancel) { this.searchPressed = false; }
        })
        .onClick(() => { this.openSearch(); })
    }.width(56).height(56).borderRadius(28)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
      .backgroundBlurStyle(this.surfaceBlur())
      .systemMaterial(this.surfaceMaterial(this.darkNow()))
      .border({ width: 1, color: this.pc('#F0FFFFFF', '#69FFFFFF') })
      .shadow({ radius: 16, color: this.accentShadow(), offsetY: 5 })
      .scale({ x: this.searchPressed ? 0.92 : 1, y: this.searchPressed ? 0.92 : 1 })
      .animation({ duration: this.animEnabled ? 110 : 0, curve: Curve.EaseOut })
      .margin({ right: 20, bottom: this.gestureInset + 86 })
      .geometryTransition('discover_search').transition(TransitionEffect.IDENTITY)
  }

  @Builder
  SearchView() {
    Column() {
      Stack({ alignContent: Alignment.Bottom }) {
        if (this.searching) {
          Row() {
            LoadingProgress().width(20).height(20)
            Text('搜索中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
          }
          .padding(20)
        } else if (this.searchError !== '') {
          Text(this.searchError).fontSize(13).fontColor(this.tc('#D93025')).padding(16)
        } else if (!this.searchDone) {
          Scroll() {
            Column() {
          if (this.recentSearches.length > 0) {
            Row() {
              Text('最近搜索').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
              Blank()
              Text('清空').fontSize(14).fontColor(this.accentInk()).padding(10)
                .onClick(() => { this.saveSearches([]); })
            }.width('100%').padding({ left: 16, right: 6, top: 10 })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.recentSearches, (word: string) => {
                Button(word).fontSize(14).height(36).margin({ right: 8, bottom: 8 }).constraintSize({ maxWidth: '98%' })
                  .fontColor(this.tc('#333333')).backgroundColor(this.cardBg())
                  .onClick(() => { this.keyword = word; this.doSearch(); })
              }, (word: string) => word)
            }.padding({ left: 14, right: 14 }).width('100%')
          } else {
            Text('输入关键词，或粘贴动态、用户和圈子链接').fontSize(12).fontColor(this.tc('#999999')).padding(24)
          }
            }.width('100%')
          }.width('100%').constraintSize({ maxHeight: '100%' }).align(Alignment.Bottom)
        } else {
          Scroll(this.resultScroller) {
            Column() {
              if (this.searchCategory === 4) {
                ForEach(this.searchPosts.filter((p: PostUi) => !!p.hasVideo), (p: PostUi) => {
                  this.PostCard(p, 'search')
                }, (p: PostUi) => JSON.stringify([p.id, p.liked, p.likeCount, p.commentCount]))
                if (!this.searchPosts.some((p: PostUi) => !!p.hasVideo)) {
                  Text('本次搜索结果中没有视频').fontSize(13).fontColor(this.tc('#777777')).padding(20)
                }
              }
              if ((this.searchCategory === 0 || this.searchCategory === 1) && this.searchPosts.length > 0) {
                Text('动态（' + this.searchPosts.length + '）')
                  .fontSize(14).fontWeight(FontWeight.Bold).width('100%').margin({ top: 8, bottom: 6 })
                  .fontColor(this.tc('#111111'))
                ForEach(this.searchPosts, (item: PostUi) => {
                  this.PostCard(item, 'search')
                }, (item: PostUi) => 's_' + item.id + '_' + item.liked + '_' + item.likeCount + '_' + item.commentCount)
              }
              if ((this.searchCategory === 0 || this.searchCategory === 2) && this.searchUsers.length > 0) {
                Text('用户（' + this.searchUsers.length + '）')
                  .fontSize(14).fontWeight(FontWeight.Bold).width('100%').margin({ top: 12, bottom: 6 })
                  .fontColor(this.tc('#111111'))
                ForEach(this.searchUsers, (u: UserUi) => {
                  Row() {
                    Stack() { this.UserAvatar(u.avatarUrl, u.screenName, 36) }
                      .onClick((e: ClickEvent) => { this.openUser(u.username || u.id, u.screenName, u.avatarUrl, e.target.area); })
                    Column() {
                      Text(u.screenName).fontSize(14).fontWeight(FontWeight.Medium)
                        .fontColor(this.tc('#111111'))
                      Text((this.displayHandle(u.username, u.id) !== '' ? this.displayHandle(u.username, u.id) + ' · ' : '') + u.followerCount + ' 粉丝')
                        .fontSize(11).fontColor(this.tc('#999999'))
                      if (u.bio !== '') {
                        Text(u.bio).fontSize(12).fontColor(this.tc('#666666')).maxLines(2)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                    }
                    .alignItems(HorizontalAlign.Start)
                    .margin({ left: 10 })
                    .layoutWeight(1)
                  }
                  .width('100%')
                  .padding(10)
                  .backgroundColor(this.cardBg())
                  .backgroundBlurStyle(this.cardBlur())
                  .border({ width: 0, color: this.cardBorder() })
                  .borderRadius(14)
                  .shadow({ radius: 6, color: this.cardShadow(), offsetY: 2 })
                  .margin({ bottom: 8 })
                  .onClick(() => {
                    this.openUser(u.username, u.screenName);
                  })
                }, (u: UserUi) => 'u_' + u.username)
              }
              if ((this.searchCategory === 0 || this.searchCategory === 3) && this.searchTopics.length > 0) {
                Text('圈子（' + this.searchTopics.length + '）')
                  .fontSize(14).fontWeight(FontWeight.Bold).width('100%').margin({ top: 12, bottom: 6 })
                  .fontColor(this.tc('#111111'))
                ForEach(this.searchTopics, (t: TopicUi) => {
                  Column() {
                    Text(t.content).fontSize(14).fontWeight(FontWeight.Medium).width('100%')
                      .fontColor(this.tc('#111111'))
                    if (t.followersCount >= 0) {
                      Text(t.followersCount + ' 人关注')
                        .fontSize(11).fontColor(this.tc('#777777')).width('100%').margin({ top: 2 })
                    }
                    if (t.briefIntro !== '') {
                      Text(t.briefIntro).fontSize(12).fontColor(this.tc('#666666')).width('100%').margin({ top: 4 }).maxLines(2)
                    }
                  }
                  .width('100%')
                  .padding(10)
                  .backgroundColor(this.cardBg())
                  .backgroundBlurStyle(this.cardBlur())

                  .border({ width: 1.5, color: this.cardBorder() })
                  .borderRadius(14)
                  .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
                  .margin({ bottom: 8 })
                  .alignItems(HorizontalAlign.Start)
                  .onClick(() => {
                    this.openTopic(t.id, t.content);
                  })
                }, (t: TopicUi) => 't_' + t.id)
              }
              if ((this.searchCategory === 0 && this.searchPosts.length + this.searchUsers.length + this.searchTopics.length === 0) ||
                (this.searchCategory === 1 && this.searchPosts.length === 0) ||
                (this.searchCategory === 2 && this.searchUsers.length === 0) ||
                (this.searchCategory === 3 && this.searchTopics.length === 0)) {
                if (this.searchCategory !== 1 && this.searchCategory !== 2 && this.searchingTopics) {
                  Text('正在查找圈子…').fontSize(13).fontColor(this.tc('#666666')).padding(20)
                } else if (this.searchCategory !== 1 && this.searchCategory !== 2 && this.topicLookupFailed) {
                  Text('圈子暂时加载失败，请重新搜索').fontSize(13).fontColor(this.tc('#666666')).padding(20)
                } else {
                  Text('本次搜索未返回该类结果，试试其他关键词').fontSize(13).fontColor(this.tc('#666666')).padding(20)
                }
              }
            }
            .width('100%')
            .padding({ left: 12, right: 12, bottom: 12 })
          }
          .width('100%')
          .height('100%')
          .align(Alignment.TopStart)
        }
      }.width('100%').layoutWeight(1).clip(true)
      Row({ space: 6 }) {
        ForEach(['综合', '动态', '用户', '圈子', '视频'], (label: string, index: number) => {
          Button(label, { type: ButtonType.Capsule }).padding(0)
            .layoutWeight(1)
            .height(40)
            .fontSize(14)
            .fontWeight(this.searchCategory === index ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(this.searchCategory === index ? this.onAccent() : this.tc('#555555'))
            .backgroundColor(this.searchCategory === index ? this.accentBg() : Color.Transparent)
            .borderRadius(17)
            .onClick(() => {
              this.searchCategory = index;
              if (this.searchDone) { this.resultScroller.scrollEdge(Edge.Top); }
            })
        }, (label: string) => label)
      }
      .width('94%').margin({ top: 8 })
      Row() {
        this.GlassButton($r('sys.symbol.chevron_left'), '返回', () => { this.closeSearch(); })
        Search({ placeholder: '动态、用户、圈子、视频', value: this.keyword }).margin({ left: 8 })
          .placeholderFont({ size: 14 })
          .enableHapticFeedback(true)
          .cancelButton({ style: CancelButtonStyle.INPUT })
          .layoutWeight(1)
          .height(40)
          .fontColor(this.tc('#111111'))
          .placeholderColor(this.tc('#999999'))
          .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
          .borderRadius(10)
          .onChange((value: string) => {
            this.keyword = value;
            this.searchSeq++;
            this.searchingTopics = false;
            this.topicLookupFailed = false;
            this.searching = false;
            this.searchDone = false;
            this.searchError = '';
          })
          .onSubmit(() => {
            this.doSearch();
          })
        Button('搜索')
          .height(40)
          .margin({ left: 8 })
          .backgroundColor(this.accentBg())
          .fontColor(this.onAccent())
          .onClick(() => {
            this.doSearch();
          })
      }
      .width('96%')
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .margin({ top: 6, bottom: 4 })
      .borderRadius(24)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
      .backgroundBlurStyle(this.surfaceBlur()).systemMaterial(this.surfaceMaterial(this.darkNow(), true))
      .border({ width: 1, color: this.cardBorder() })
    }
    .width('100%')
    .height('100%')
    .padding({ top: 10 })
    .backgroundColor(this.pageBg())
    .transition(this.animEnabled ? TransitionEffect.OPACITY : TransitionEffect.IDENTITY)
  }

  @Builder
  DiscoverHeader() {
    Column() {
      Text('发现').fontSize(26).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
        .width('100%').height(40).textAlign(TextAlign.Start)

      // 发现页顶部搜索入口：点击进入搜索页，支持动态、用户和圈子
      Row({ space: 8 }) {
        this.LineIcon('search', 16, this.tc('#888888'))
        Text('搜索动态、用户和圈子')
          .fontSize(14)
          .fontColor(this.tc('#888888'))
        Blank()
      }
      .width('100%')
      .height(40)
      .padding({ left: 12, right: 12 })
      .margin({ top: 10 })
      .borderRadius(20)
      .backgroundColor(this.pc('#F1F2F4', '#252528'))
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        this.openSearch();
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 8 })
  }

  @Builder
  DiscoverView() {
    Column() {
      this.DiscoverHeader()

      if (this.recommendedTopics().length > 0) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.recommendedTopics(), (topic: TopicUi) => {
              Button('#' + topic.content, { type: ButtonType.Capsule })
                .fontSize(13).fontWeight(FontWeight.Normal).height(34)
                .fontColor(this.tc('#111111'))
                .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                .borderRadius(16)
                .backgroundColor(this.pc('#F5F5F7', '#222225'))
                .border({ width: 1, color: this.pc('#E6E8EC', '#333336') })
                .onClick(() => {
                  this.openTopic(topic.id, topic.content);
                })
            }, (topic: TopicUi) => topic.id + '_' + topic.content)
          }
          .padding({ left: 16, right: 16 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .margin({ bottom: 8 })
      }

      if (this.discoverLoading && this.discoverPosts.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), moving: this.animEnabled, dark: this.darkNow() })
          Text('正在逛动态广场…').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.discoverError !== '' && this.discoverPosts.length === 0) {
        Column() {
          Text(this.discoverError).fontSize(13).fontColor(this.tc('#D93025'))
          Text('点击重试').fontSize(13).fontColor(this.accentInk()).margin({ top: 8 }).onClick(() => {
            this.loadDiscover(true);
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else if (this.discoverPosts.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), dark: this.darkNow() })
          Text('还没有发现内容').fontSize(14).fontColor(this.tc('#888888'))
          Button('重新加载').fontSize(14).margin({ top: 12 })
            .backgroundColor(this.accentBg()).fontColor(this.isYellow() ? '#111111' : '#FFFFFF')
            .onClick(() => { this.loadDiscover(true); })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(40)
      } else {
        Refresh({ refreshing: this.discoverRefreshing }) {
          List({ space: 10, scroller: this.discoverScroller }) {
            LazyForEach(this.discoverSource, (item: PostUi) => {
              ListItem() {
                this.PostCard(item, 'discover')
              }
            }, (item: PostUi) => 'discover_' + this.discoverSource.key(item.id))
            ListItem() {
              Row() {
                if (this.discoverLoading || this.discoverLoadingMore) {
                  LoadingProgress().width(20).height(20)
                  Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
                } else if (this.discoverHasMore) {
                  Button('加载更多').height(36).fontSize(13)
                    .fontColor(this.accentInk()).backgroundColor(this.accentSoftBg())
                    .onClick(() => { this.loadDiscover(false); })
                } else {
                  Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
                }
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding({ top: 12, bottom: 16 })
            }
          }
          .width('100%')
          .height('100%')
          .padding({ left: 12, right: 12 })
          .contentEndOffset(104 + this.gestureInset)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .onScrollStart(() => { this.barScrolling(1, true); })
          .onScrollStop(() => { this.barScrolling(1, false); })
          .onReachEnd(() => {
            if (this.activeTab === 1 && !this.discoverLoading && !this.discoverLoadingMore && this.discoverHasMore && this.discoverPosts.length > 0) {
              this.loadDiscover(false);
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .refreshOffset(64)
        .onRefreshing(() => { this.refreshDiscover(); })
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.statusInset })
    .transition(this.tabTransition())
  }

  @Builder
  TopicSummary(info: TopicUi) {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        if (info.picture) { Image(info.picture).width(48).height(48).objectFit(ImageFit.Cover).borderRadius(12) }
        Column({ space: 4 }) {
          Text(info.content || this.topicName).fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor(this.tc('#111111')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (info.subscribers || info.followersCount >= 0) {
            Text(info.subscribers || (info.followersCount + ' 人关注')).fontSize(12).fontColor(this.tc('#777777'))
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        if (info.postsCount > 0) { Text(info.postsCount + ' 条动态').fontSize(12).fontColor(this.tc('#777777')) }
      }.width('100%')
      if (info.briefIntro) {
        Text(info.briefIntro).fontSize(14).lineHeight(22).fontColor(this.tc('#555555'))
          .maxLines(this.topicExpanded ? 1000 : 3).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (info.briefIntro.length > 55) {
          Text(this.topicExpanded ? '收起' : '展开简介').fontSize(13).fontColor(this.accentInk())
            .onClick(() => { this.topicExpanded = !this.topicExpanded; })
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding(14).borderRadius(16).backgroundColor(this.cardBg())
  }

  @Builder
  TopicView() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
      if (!this.topicPosts.length && this.topicInfo) {
        Scroll() { this.TopicSummary(this.topicInfo) }.width('92%').constraintSize({ maxHeight: '40%' })
      }
      if (this.topicLoading && this.topicPosts.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), moving: this.animEnabled, dark: this.darkNow() })
          Text('正在加载话题动态…').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.topicError !== '' && this.topicPosts.length === 0) {
        Column() {
          Text(this.topicError).fontSize(13).fontColor(this.tc('#D93025'))
          Text('点击重试').fontSize(13).fontColor(this.accentInk()).margin({ top: 8 }).onClick(() => {
            this.loadTopic(true);
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else if (this.topicPosts.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), dark: this.darkNow() })
          Text('这个话题下还没有动态').fontSize(14).fontColor(this.tc('#888888'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(40)
      } else {
        List({ space: 10, scroller: this.topicScroller }) {
          if (this.topicInfo) {
            ListItem() { this.TopicSummary(this.topicInfo) }
          }
          ForEach(this.topicPosts, (item: PostUi) => {
            ListItem() {
              this.PostCard(item, 'topic')
            }
          }, (item: PostUi) => item.id + '_' + item.liked + '_' + item.likeCount + '_' + item.commentCount)
          ListItem() {
            Row() {
              if (this.topicLoadingMore) {
                LoadingProgress().width(20).height(20)
                Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
              } else if (this.topicHasMore) {
                Button('加载更多').height(36).fontSize(13)
                  .fontColor(this.accentInk()).backgroundColor(this.accentSoftBg())
                  .onClick(() => { this.loadTopic(false); })
              } else {
                Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding({ top: 12, bottom: 28 })
          }
        }
        .width('100%')
        .height('100%')
        .layoutWeight(1)
        .padding({ left: 12, right: 12 })
        .contentEndOffset(80)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .onReachEnd(() => {
          if (!this.topicLoading && !this.topicLoadingMore && this.topicHasMore && this.topicPosts.length > 0) {
            this.loadTopic(false);
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .alignItems(HorizontalAlign.Center)
      Row() {
        this.GlassButton($r('sys.symbol.chevron_left'), '返回', () => { this.closeTopic(); })
      }.margin({ bottom: 18, right: 18 })
    }.width('100%').height('100%')
    .transition(this.slideXTransition())
  }
  private noticeEmptyText(): string {
    if (this.noticeCategory === 'all') { return '暂无通知'; }
    if (this.noticeCategory === 'comment') {
      return '暂无评论和回复';
    }
    if (this.noticeCategory === 'like') {
      return '暂无点赞';
    }
    if (this.noticeCategory === 'mention') {
      return '暂时没有人提到你';
    }
    return '暂无新增关注';
  }

  @Builder
  NoticeTabItem(title: string, key: string) {
    Button({ type: ButtonType.Normal }) {
      Column() {
        Text(title)
          .fontSize(14)
          .fontWeight(this.noticeCategory === key ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.noticeCategory === key ? this.accentInk() : this.tc('#888888'))
          .maxLines(1)
        Row()
          .width(22)
          .height(3)
          .borderRadius(1.5)
          .backgroundColor(this.accentBg())
          .margin({ top: 5 })
          .opacity(this.noticeCategory === key ? 1 : 0)
      }
    }.layoutWeight(1).backgroundColor(Color.Transparent).height(42).padding(0)
    .accessibilityText(title + (this.noticeCategory === key ? '，已选中' : ''))
    .onClick(() => {
      this.switchNoticeCategory(key);
    })
  }

  @Builder
  NoticeView() {
    Column() {
      // 四类通知：评论与回复 / 点赞 / @我的 / 新增关注
      Row() {
        this.NoticeTabItem('全部', 'all')
        this.NoticeTabItem('评论', 'comment')
        this.NoticeTabItem('点赞', 'like')
        this.NoticeTabItem('@我的', 'mention')
        this.NoticeTabItem('关注', 'follow')
      }
      .width('100%')
      .padding({ left: 8, right: 8, top: 6 })
      Divider()
        .strokeWidth(0.5)
        .color(this.pc('#E6E8EC', '#2A2A2E'))

      if (this.noticesLoading && this.notices.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), moving: this.animEnabled, dark: this.darkNow() })
          Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else if (this.noticesError !== '' && this.notices.length === 0) {
        Column() {
          Text(this.noticesError).fontSize(13).fontColor(this.tc('#D93025'))
          Text('点击重试').fontSize(13).fontColor(this.accentInk()).margin({ top: 8 }).onClick(() => {
            this.loadNotifications(true);
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else if (this.filteredNotices().length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), dark: this.darkNow() })
          Text(this.noticeEmptyText())
            .fontSize(13)
            .fontColor(this.tc('#999999'))
          if (!this.noticesLoading) {
            Button('刷新通知').height(36).fontSize(13).fontColor(this.accentInk())
              .backgroundColor(this.accentSoftBg()).margin({ top: 12 })
              .onClick(() => { this.loadNotifications(true); })
          }
          if (this.noticesHasMore) {
            Text(this.noticesLoading ? '加载中…' : '加载更多')
              .fontSize(13)
              .fontColor(this.accentInk())
              .margin({ top: 10 })
              .onClick(() => {
                if (!this.noticesLoading) {
                  this.loadNotifications(false);
                }
              })
          }
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        Refresh({ refreshing: this.noticesRefreshing }) {
        List({ scroller: this.noticeScroller }) {
          ForEach(this.filteredNotices(), (n: NoticeUi) => {
            ListItem() {
              Column() {
                Row() {
                Stack() { this.UserAvatar(n.actorAvatar, n.actorName === '' ? '即友' : n.actorName, 36) }
                  .accessibilityText('用户主页')
                  .onClick((e: ClickEvent) => { this.openUser(n.actorUsername, n.actorName, n.actorAvatar, e.target.area); })
                  Column() {
                    Row() {
                      Text(n.actorName === '' ? '即友' : n.actorName).fontSize(14).fontWeight(FontWeight.Medium)
                        .fontColor(this.tc('#111111'))
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                        .constraintSize({ maxWidth: 128 })
                      .onClick(() => { this.openUser(n.actorUsername, n.actorName); })
                      Text(n.actionText).fontSize(13).fontColor(this.tc('#666666')).margin({ left: 6 })
                        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(n.timeText).fontSize(11).fontColor(this.tc('#999999')).margin({ left: 6 })
                    }
                    .width('100%')
                    if (n.text !== '') {
                      this.CompactText(compactBody(n.text), true, true)
                    }
                    if (n.targetId !== '' || n.targetText !== '' || n.targetImageUrl !== '') {
                      // 点赞 / 评论 / 提到等消息下方：相关动态的缩略图 + 部分文字预览
                      if (!n.isLike) {
                        Text('原动态')
                          .fontSize(11)
                          .fontColor(this.tc('#999999'))
                          .margin({ top: 8 })
                          .width('100%')
                      }
                      Row({ space: 10 }) {
                        if (n.targetImageUrl !== '') {
                          Image(n.targetImageUrl)
                            .width(52)
                            .height(52)
                            .borderRadius(8)
                            .objectFit(ImageFit.Cover)
                            .backgroundColor(this.pc('#ECEDEF', '#2C2C2E'))
                        } else {
                          Stack({ alignContent: Alignment.Center }) {
                            Text('“')
                              .fontSize(30)
                              .fontWeight(FontWeight.Bold)
                              .fontColor(this.accentCoralInk())
                          }
                          .width(52)
                          .height(52)
                          .borderRadius(8)
                          .backgroundColor(this.accentCoralBg())
                        }
                        Text(n.targetText !== '' ? n.targetText : (n.targetImageUrl !== '' ? '图片动态' : (n.isLike ? '该动态暂不可见' : '原动态暂不可见')))
                          .fontSize(12)
                          .lineHeight(18)
                          .fontColor(this.tc('#555555'))
                          .maxLines(2)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                      }
                      .width('100%')
                      .padding(8)
                      .margin({ top: n.isLike ? 8 : 4 })
                      .backgroundColor(this.pc('#F5F6F8', '#1D1D1F'))
                      .borderRadius(10)
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => {
                        this.openDetailById(n.targetId, n.kind === 'comment' || n.isMention);
                      })
                    }
                  }
                  .layoutWeight(1)
                  .margin({ left: 10 })
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 12 })
                .alignItems(VerticalAlign.Top)
                Divider()
                  .strokeWidth(0.5)
                  .color(this.pc('#E6E8EC', '#2A2A2E'))
                  .margin({ left: 62, right: 16 })
              }
              .width('100%')
            }
          }, (n: NoticeUi, i: number) => n.id || 'notice_' + i)
          ListItem() {
            Row() {
              if (this.noticesLoading) {
                LoadingProgress().width(20).height(20)
                Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
              } else if (this.noticesHasMore) {
                Button('加载更多').height(36).fontSize(13)
                  .fontColor(this.accentInk()).backgroundColor(this.accentSoftBg())
                  .onClick(() => { this.loadNotifications(false); })
              } else {
                Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding({ top: 12, bottom: 16 })
          }
        }
        .width('100%')
        .height('100%')
        .contentEndOffset(104 + this.gestureInset)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .onScrollStart(() => { this.barScrolling(2, true); })
        .onScrollStop(() => { this.barScrolling(2, false); })
        .onReachEnd(() => {
          if (this.activeTab === 2 && !this.noticesLoading && this.noticesHasMore) {
            this.loadNotifications(false);
          }
        })
        }
        .width('100%')
        .layoutWeight(1)
        .refreshOffset(64)
        .onRefreshing(() => { this.refreshNotices(); })
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: 4 + this.statusInset })
    .transition(this.tabTransition())
  }
  private closeProfileEditor(): void {
    if (this.profileSaving) { return; }
    this.blurInput();
    this.profileEditor = false;
    this.profileBeforeEdit = [];
    this.profileDraft = [];
  }

  private async saveAccountProfile(): Promise<void> {
    if (this.profileSaving || !this.profileEditor || !this.accountKey || this.profileBeforeEdit.length !== 4) { return; }
    const epoch = this.sessionEpoch;
    const key = this.accountKey;
    const before = this.profileBeforeEdit;
    const draft = this.profileDraft.map((v: string) => v.trim());
    const name = draft[0] !== before[0].trim() ? draft[0] : undefined;
    const bio = draft[1] !== before[1].trim() ? draft[1] : undefined;
    const online = name !== undefined || bio !== undefined;
    const extras = draft[2] !== before[2] || draft[3] !== before[3];
    if (!online && !extras) { this.closeProfileEditor(); return; }
    if (name === '') { this.toast('昵称不能为空'); return; }
    if (online && this.offline) { this.toast('请连接网络后保存账号资料'); return; }
    const current = (): boolean => epoch === this.sessionEpoch && key === this.accountKey;
    this.profileSaving = true;
    let submitted = false;
    try {
      if (online) {
        const api = JikeApi.get();
        const latest = await api.getProfile('');
        if (!current()) { return; }
        if ((latest.id || latest.username) !== key) { this.toast('账号已变化，请重新打开资料页'); return; }
        if ((name !== undefined && latest.screenName !== before[0] && latest.screenName !== name) ||
          (bio !== undefined && latest.bio !== before[1] && latest.bio !== bio)) {
          this.profile = latest;
          this.toast('资料已在其他设备修改，请重新打开编辑页核对');
          return;
        }
        if ((name !== undefined && latest.screenName !== name) || (bio !== undefined && latest.bio !== bio)) {
          await api.editProfile(name, bio);
        }
        submitted = true;
        if (!current()) { return; }
        const updated = await api.getProfile('');
        if (!current()) { return; }
        if ((updated.id || updated.username) !== key) { this.toast('账号已变化，无法核对保存结果'); return; }
        this.profileSeq++;
        this.profile = updated;
        if ((name !== undefined && updated.screenName !== name) || (bio !== undefined && updated.bio !== bio)) {
          this.toast('账号资料尚未更新，请稍后刷新核对');
          return;
        }
        this.profileBeforeEdit = [updated.screenName, updated.bio, before[2], before[3]];
      }
      if (extras) {
        const store = this.composePrefs;
        if (!store) { this.toast('本机资料暂不可用'); return; }
        const local = ['', '', draft[2], draft[3]];
        await store.put('profile_local_v1', local);
        await store.flush();
        if (!current()) { return; }
        this.profileFields = local;
      }
      this.profileSaving = false;
      this.closeProfileEditor();
      this.toast(online ? '账号资料已更新' : '本机展示已更新');
    } catch (err) {
      if (current()) {
        this.toast(submitted ? '已提交，请刷新核对账号资料及本机展示' : ((err as Error).message || '未能保存，请重试'));
      }
    } finally {
      if (current()) { this.profileSaving = false; }
    }
  }

  private async changeProfileField(field: string, visible: boolean): Promise<void> {
    const store = this.composePrefs;
    if (!store || this.hiddenProfile.includes(field) !== visible) { return; }
    const old = this.hiddenProfile.slice();
    const next = visible ? old.filter((v: string) => v !== field) : old.concat([field]);
    this.hiddenProfile = next;
    try {
      await store.put('profile_hidden_v1', next);
      await store.flush();
    } catch (_) {
      if (store === this.composePrefs && JSON.stringify(this.hiddenProfile) === JSON.stringify(next)) {
        this.hiddenProfile = old;
        this.toast('展示设置保存失败');
      }
    }
  }

  @Builder
  ProfileEditorPanel() {
    Column({ space: 12 }) {
      Row() {
        Button('取消').backgroundColor(Color.Transparent).fontColor(this.tc('#666666'))
          .onClick(() => { this.closeProfileEditor(); })
        Blank()
        Text('编辑个人资料').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
        Blank()
        Button(this.profileSaving ? '同步中' : '保存').backgroundColor(this.accentBg()).fontColor(this.onAccent())
          .enabled(!this.profileSaving).onClick(() => { this.saveAccountProfile(); })
      }.width('100%')
      Scroll() {
        Column({ space: 8 }) {
          Text('昵称和简介将同步到即刻账号，其他人也能看到。').fontSize(13)
            .fontColor(this.tc('#666666')).lineHeight(20).margin({ bottom: 5 })
          ForEach(['昵称', '个人简介', '所在地', '兴趣爱好'], (label: string, i: number) => {
            if (i === 2) {
              Text('仅本机展示 · 不同步到即刻').fontSize(13).fontColor(this.tc('#777777')).margin({ top: 10 })
            }
            Text(label).fontSize(14).fontColor(this.tc('#555555')).fontWeight(FontWeight.Medium)
            TextInput({ text: this.profileDraft[i] || '', placeholder: (i === 0 ? this.profile.screenName :
              i === 1 ? this.profile.bio : i === 2 ? this.profile.location : '') || ('填写' + label) })
              .height(44).maxLength(i === 1 ? 180 : i === 3 ? 80 : 32).fontSize(15)
              .fontColor(this.tc('#111111')).backgroundColor(this.pc('#EEF2F4', '#34363B'))
              .enabled(!this.profileSaving).borderRadius(14).onChange((v: string) => { this.profileDraft[i] = v; })
          }, (label: string) => label)
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('76%').padding({ left: 18, right: 18, top: 16, bottom: 12 + this.gestureInset })
      .borderRadius({ topLeft: 26, topRight: 26 }).backgroundColor(this.pageBg())
      .transition(this.panelTransition('70%', '14%'))
  }

  @Builder
  ProfilePreferences() {
    Column() {
      Row() {
        Text('个人主页').fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
        Blank()
        Button('编辑个人资料').fontSize(14).height(36).backgroundColor(this.accentSoftBg()).fontColor(this.accentInk())
          .onClick(() => {
            if (!this.accountKey || !this.profileLoaded) { this.toast('账号资料尚未就绪'); return; }
            this.profileBeforeEdit = [this.profile.screenName, this.profile.bio, this.profileFields[2] || '', this.profileFields[3] || ''];
            this.profileDraft = this.profileBeforeEdit.slice();
            this.profileEditor = true;
          })
      }.width('100%')
      Row() {
        Text('资料展示设置').fontSize(15).fontColor(this.tc('#111111'))
        Blank()
        Text(this.profileOptions ? '收起' : '选择展示项').fontSize(13).fontColor(this.accentInk())
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.accentInk()])
          .rotate({ angle: this.profileOptions ? 90 : 0 }).margin({ left: 4 })
      }.width('100%').height(46).onClick(() => {
        if (!this.composePrefs) { this.toast('账号资料尚未就绪'); return; }
        this.getUIContext().animateTo({ duration: this.animEnabled ? 240 : 0, curve: Curve.FastOutSlowIn },
          () => { this.profileOptions = !this.profileOptions; });
      })
      if (this.profileOptions) {
        Column() {
          Text('只影响本机显示，不改变对外公开范围。').fontSize(12).fontColor(this.tc('#777777')).width('100%')
          ForEach(['即刻号', '个人简介', '认证信息', '所在地', '加入时间', '兴趣爱好', '主页访客'], (field: string) => {
            Row() {
              Text(field).fontSize(14).fontColor(this.tc('#111111'))
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: !this.hiddenProfile.includes(field) })
                .selectedColor(this.accentBg()).accessibilityText(field)
                .onChange((v: boolean) => { this.changeProfileField(field, v); })
            }.width('100%').height(46)
          }, (field: string) => field)
        }.width('100%').transition(this.panelTransition('90%', '0%'))
      }
    }.width('100%').padding({ top: 13, left: 14, right: 14, bottom: 4 }).margin({ bottom: 10 })
      .borderRadius(16).backgroundColor(this.cardBg()).border({ width: 1, color: this.cardBorder() })
  }

  @Builder
  SettingsView() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(21).fontWeight(FontWeight.Medium)
            .fontColor([this.tc('#111111')])
        }.width(42).height(42).backgroundColor(Color.Transparent).accessibilityText('返回')
          .onClick(() => { this.handleScreenBack(); })
        Text('设置').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).margin({ left: 2 })
        Blank()
      }
      .width('92%')
      .padding({ left: 3, right: 12, top: 2, bottom: 2 })
      .margin({ top: 10, bottom: 6 })
      .borderRadius(24)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
      .backgroundBlurStyle(this.surfaceBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
      .border({ width: 1.5, color: this.hasGlass ? (this.darkNow() ? '#40FFFFFF' : '#A6FFFFFF') : this.barBorder() })
      .shadow({ radius: 28, color: this.darkNow() ? '#73000000' : '#38101828', offsetY: 10 })
      .systemMaterial(this.surfaceMaterial(this.darkNow()))

      Scroll() {
        Column() {
          this.ProfilePreferences()
          // 外观
          Column() {
            Text('深浅色模式').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).width('100%')
            Text('选择「跟随系统」时会读取设备的深色模式设置（随下次启动生效）').fontSize(11).fontColor(this.tc('#999999')).width('100%').margin({ top: 4 })
            Row({ space: 8 }) {
              Button('跟随系统', { type: ButtonType.Capsule }).padding(0)
                .fontSize(13)
                .fontWeight(this.themeMode === 'system' ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(this.themeMode === 'system' ? this.onAccent() : this.tc('#666666'))
                .height(36).layoutWeight(1).borderRadius(18)
                .backgroundColor(this.themeMode === 'system' ? this.accentBg() : this.pc('#F0F0F2', '#2C2C2E'))
                .onClick(() => { this.applyTheme('system'); })
              Button('浅色', { type: ButtonType.Capsule }).padding(0)
                .fontSize(13)
                .fontWeight(this.themeMode === 'light' ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(this.themeMode === 'light' ? this.onAccent() : this.tc('#666666'))
                .height(36).layoutWeight(1).borderRadius(18)
                .backgroundColor(this.themeMode === 'light' ? this.accentBg() : this.pc('#F0F0F2', '#2C2C2E'))
                .onClick(() => { this.applyTheme('light'); })
              Button('深色', { type: ButtonType.Capsule }).padding(0)
                .fontSize(13)
                .fontWeight(this.themeMode === 'dark' ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(this.themeMode === 'dark' ? this.onAccent() : this.tc('#666666'))
                .height(36).layoutWeight(1).borderRadius(18)
                .backgroundColor(this.themeMode === 'dark' ? this.accentBg() : this.pc('#F0F0F2', '#2C2C2E'))
                .onClick(() => { this.applyTheme('dark'); })
            }
            .width('100%')
            .margin({ top: 12 })
          }
          .width('100%').padding(14)
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())

          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

          // 主题配色
          Column() {
            Text('主题配色').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).width('100%')
            AccentPicker({ current: this.accentStyle, dark: this.darkNow(),
              onPick: (key: string) => { this.applyAccent(key); } })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text('显示状态板块').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
              Text('在关注页顶部显示好友状态').fontSize(12).fontColor(this.tc('#888888'))
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Toggle({ type: ToggleType.Switch, isOn: this.showStories })
              .selectedColor(this.accentBg()).onChange((on: boolean) => { this.setShowStories(on); })
          }.width('100%')
          Divider().strokeWidth(0.5).color(this.pc('#E5E5EA', '#3A3A3C'))
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text('滑动时收起底栏').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
          Text('停止滑动约 0.6 秒后平滑展开').fontSize(12).fontColor(this.tc('#888888'))
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Toggle({ type: ToggleType.Switch, isOn: this.autoHideBar })
              .selectedColor(this.accentBg()).onChange((on: boolean) => { this.setAutoHideBar(on); })
          }.width('100%')
        }.width('100%').padding(14).margin({ top: 10 })
        .backgroundColor(this.cardBg()).borderRadius(16)
        .shadow({ radius: 12, color: this.cardShadow(), offsetY: 4 })
          // 动效
          Row() {
            Column() {
              Text('页面切换动画').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
              Text('关闭后，页面与 Tab 切换立即显示，不再滑入或淡入').fontSize(11).fontColor(this.tc('#999999')).margin({ top: 4 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.animEnabled })
              .selectedColor(this.isYellow() ? '#FFD60A' : this.accentBg())
              .onChange((isOn: boolean) => {
                this.animEnabled = isOn;
                this.persistSetting('anim', isOn);
              })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())

          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })

          // 其他
          Column() {
            Row() {
              Text('重置为默认设置').fontSize(14).fontColor(this.tc('#111111'))
              Blank()
              Text('恢复').fontSize(13).fontColor(this.accentInk())
            }
            .width('100%')
            .padding({ top: 4, bottom: 10 })
            .onClick(() => {
              this.resetSettings();
            })
          Text('跟随系统 · 森林绿 · 显示状态 · 底栏常驻 · 动画开启').fontSize(11).fontColor(this.tc('#999999')).width('100%')
            Divider().strokeWidth(0.5).color(this.pc('#E5E5EA', '#3A3A3C')).margin({ top: 12, bottom: 12 })
            Text('关于').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111')).width('100%')
            Row({ space: 12 }) {
              Image($r('app.media.icon')).width(48).height(48).borderRadius(14)
              Column({ space: 4 }) {
                Text(this.appVersion()).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
                Text('在枝间，听见彼此。').fontSize(12).fontColor(this.accentInk())
              }.alignItems(HorizontalAlign.Start)
            }.width('100%').margin({ top: 12 })
            Text('GitHub · JijieOuyang/zhijian-harmony')
              .fontSize(14).fontColor(this.linkBlue()).width('100%').padding({ top: 12, bottom: 6 })
              .accessibilityText('GitHub 项目地址 ' + PROJECT_ADDRESS)
              .onClick(() => { this.openWeb(PROJECT_ADDRESS); })
              .bindContextMenu(this.LinkOptions(PROJECT_ADDRESS), ResponseType.LongPress)
            Text('独立开发的 HarmonyOS 客户端，与即刻官方无关。仅供学习研究，服务接口变更可能影响使用。')
              .fontSize(12).lineHeight(19).fontColor(this.tc('#666666')).width('100%').margin({ top: 10 })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())

          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

          // 退出登录（从「我」页移到设置页）
          Button('退出登录')
            .width('100%')
            .height(44)
            .margin({ top: 10, bottom: 30 })
            .backgroundColor(this.cardBg())
            .backgroundBlurStyle(this.cardBlur())

            .border({ width: 1.5, color: this.cardBorder() })
            .borderRadius(16)
            .fontColor(this.tc('#D93025'))
            .fontSize(15)
            .onClick(() => {
              this.confirmLogout();
            })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 24 })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.TopStart)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.panelTransition('92%', '8%'))
  }

  // 展示 @即刻号：空值、与内部 id 相同或纯数字/掩码手机号等原始号码一律不展示
  private displayHandle(username: string, id: string): string {
    const u: string = username.trim();
    // 空值、内部 id、纯数字/掩码手机号、UUID 或长十六进制原始 ID 均不作为即刻号展示
    if (u === '' || u === id || /^[+0-9*]+$/.test(u) || /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/.test(u) ||
      /^[0-9a-fA-F]{16,}$/.test(u)) {
      return '';
    }
    return '@' + u;
  }
  @Builder
  UserView() {
    Column() {
      Row() {
        this.GlassButton($r('sys.symbol.chevron_left'), '返回', () => { this.closeUser(); })
        Text(this.userProfile.screenName !== '' ? this.userProfile.screenName : '用户主页')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.tc('#111111'))
          .margin({ left: 10 })
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      .padding({ left: 12, right: 16, top: 10, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      if (this.userLoading && this.userProfile.id === '' && !this.avatarMoving && !this.userProfile.avatarUrl) {
        Column() {
          LoadingProgress().width(28).height(28)
          Text('正在加载用户主页…').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.userError !== '' && this.userProfile.id === '') {
        Column() {
          Text(this.userError).fontSize(13).fontColor(this.tc('#D93025')).textAlign(TextAlign.Center)
          Text('点击重试')
            .fontSize(13)
            .fontColor(this.accentInk())
            .margin({ top: 10 })
            .onClick(() => {
              this.openUser(this.userProfile.username, this.userProfile.screenName);
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        Refresh({ refreshing: this.userRefreshing }) {
        List({ scroller: this.userScroller }) {
          ListItem() {
            Column() {
              Row() {
                Stack() {
                  this.UserAvatar(this.userProfile.avatarUrl, this.userProfile.screenName, 56)
                }.id('userProfileAvatar').width(56).height(56).opacity(this.avatarMoving ? 0 : 1)
                Column() {
                  Text(this.userProfile.screenName !== '' ? this.userProfile.screenName : '即友')
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.tc('#111111'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (this.displayHandle(this.userProfile.username, this.userProfile.id) !== '') {
                    Text(this.displayHandle(this.userProfile.username, this.userProfile.id))
                      .fontSize(12)
                      .fontColor(this.tc('#999999'))
                      .margin({ top: 3 })
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 12 })
                Button(this.userFollowBusy ? '处理中…' : (this.userProfile.following ? '已关注' : '关注'))
                  .fontSize(14)
                  .height(34)
                  .padding({ left: 18, right: 18 })
                  .backgroundColor(this.userProfile.following ? this.pc('#F1F2F4', '#2C2C2E') : this.accentBg())
                  .fontColor(this.userProfile.following ? this.tc('#111111') : this.onAccent())
                  .enabled(!this.userLoading && !this.userFollowBusy && !this.userRefreshing)
                  .onClick(() => {
                    this.toggleFollow();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              if (this.userProfile.bio !== '') {
                Text(this.userProfile.bio)
                  .fontSize(14)
                  .lineHeight(20)
                  .fontColor(this.tc('#444444'))
                  .margin({ top: 10 })
                  .width('100%')
              }

              Row() {
                Column() {
                  Text(String(this.userProfile.followingCount)).fontSize(17).fontWeight(FontWeight.Bold)
                    .fontColor(this.tc('#111111'))
                  Text('关注').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
                }
                .layoutWeight(1)
                .onClick(() => {
                  this.openUserList('following', this.userProfile.username, 'TA的关注');
                })
                Column() {
                  Text(String(this.userProfile.followerCount)).fontSize(17).fontWeight(FontWeight.Bold)
                    .fontColor(this.tc('#111111'))
                  Text('粉丝').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
                }
                .layoutWeight(1)
                .onClick(() => {
                  this.openUserList('follower', this.userProfile.username, 'TA的粉丝');
                })
                Column() {
              Text(this.postCountText(this.userProfile.postCount, this.userPosts.length,
                this.userPostsHasMore, this.userPostsFailed || this.userPostsLoading))
                    .fontSize(17).fontWeight(FontWeight.Bold)
                    .fontColor(this.tc('#111111'))
                  Text('动态').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
                }
                .layoutWeight(1)
              }
              .width('100%')
              .margin({ top: 16 })

              Row() {
                Text('TA 的动态').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
                Blank()
                if (this.userPosts.length > 0) {
              Text(this.postCountHint(this.userProfile.postCount, this.userPosts.length,
                this.userPostsHasMore, this.userPostsFailed || this.userPostsLoading)).fontSize(12).fontColor(this.tc('#999999'))
                }
              }
              .width('100%')
              .margin({ top: 18, bottom: 6 })
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 4 })
            .alignItems(HorizontalAlign.Start)
          }

        LazyForEach(this.userPostsSource, (item: PostUi) => {
            ListItem() {
              Column() {
                this.PostCard(item, 'user')
              }
              .width('100%')
              .padding({ left: 16, right: 16 })
              .margin({ bottom: 10 })
            }
        }, (item: PostUi) => 'user_' + this.userPostsSource.key(item.id))

          ListItem() {
            Row() {
          if (this.userPostsLoading || (this.userPostsHasMore && !this.userPostsFailed)) {
                LoadingProgress().width(18).height(18)
                Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
          } else if (this.userPostsFailed) {
            Button('重新加载').height(36).fontSize(13)
                .backgroundColor(this.accentSoftBg()).fontColor(this.accentInk())
                .onClick(() => { this.loadUserPosts(this.userProfile.username, this.userPostsCursor === null); })
              } else if (this.userPosts.length > 0) {
                Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
              } else {
                Text('TA 还没有发布动态').fontSize(12).fontColor(this.tc('#999999'))
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding({ top: 12, bottom: 24 })
          }
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      .onScrollIndex((_first: number, last: number) => { this.nearProfileEnd(last, false); })
      .onReachEnd(() => { this.nearProfileEnd(this.userPosts.length, false); })
        }
        .width('100%')
        .layoutWeight(1)
        .refreshOffset(64)
        .onRefreshing(() => { this.refreshCurrentUser(); })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.avatarMoving ? TransitionEffect.OPACITY : this.slideXTransition())
  }

  @Builder
  UserListView() {
    Column() {
      Row() {
        this.GlassButton($r('sys.symbol.chevron_left'), '返回', () => { this.closeUserList(); })
        Text(this.userListTitle !== '' ? this.userListTitle : '用户列表')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.tc('#111111'))
          .margin({ left: 10 })
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 12, right: 16, top: 10, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      if (this.userListLoading && this.userListUsers.length === 0) {
        Column() {
          LoadingProgress().width(28).height(28)
          Text('正在加载…').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.userListError !== '' && this.userListUsers.length === 0) {
        Column() {
          Text(this.userListError).fontSize(13).fontColor(this.tc('#D93025')).textAlign(TextAlign.Center)
          Text('点击重试')
            .fontSize(13)
            .fontColor(this.accentInk())
            .margin({ top: 10 })
            .onClick(() => {
              this.loadUserList(true);
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else if (this.userListUsers.length === 0) {
        Column() {
          BranchBirds({ yellow: this.isYellow(), dark: this.darkNow() })
          Text(this.userListKind === 'following' ? '还没有关注任何人' : '还没有粉丝')
            .fontSize(13)
            .fontColor(this.tc('#999999'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        List({ scroller: this.userListScroller }) {
          ForEach(this.userListUsers, (u: UserUi) => {
            ListItem() {
              Row() {
                Stack() { this.UserAvatar(u.avatarUrl, u.screenName, 44) }
                  .onClick((e: ClickEvent) => { this.openUser(u.username || u.id, u.screenName, u.avatarUrl, e.target.area); })
                Column() {
                  Text(u.screenName !== '' ? u.screenName : '即友')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.tc('#111111'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (u.bio !== '') {
                    Text(u.bio)
                      .fontSize(12)
                      .fontColor(this.tc('#888888'))
                      .margin({ top: 3 })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  } else if (this.displayHandle(u.username, u.id) !== '') {
                    Text(this.displayHandle(u.username, u.id))
                      .fontSize(12)
                      .fontColor(this.tc('#999999'))
                      .margin({ top: 3 })
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 12 })
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 10 })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.openUser(u.username, u.screenName);
              })
            }
          }, (u: UserUi) => 'ul_' + u.username + '_' + u.id)
          ListItem() {
            Row() {
              if (this.userListLoadingMore) {
                LoadingProgress().width(18).height(18)
                Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
              } else if (this.userListHasMore) {
                Button('加载更多').height(36).fontSize(13)
                  .fontColor(this.accentInk()).backgroundColor(this.accentSoftBg())
                  .onClick(() => { this.loadUserList(false); })
              } else {
                Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding({ top: 12, bottom: 24 })
          }
        }
        .width('100%')
        .height('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .onReachEnd(() => {
          if (this.userListHasMore && !this.userListLoading && !this.userListLoadingMore) {
            this.loadUserList(false);
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.slideXTransition())
  }

  private myUsername(): string {
    return this.profile.username !== '' ? this.profile.username : this.profile.id;
  }

  @Builder
  VisitorView() {
    Column() {
      Row() {
        this.GlassButton($r('sys.symbol.chevron_left'), '返回', () => { this.closeVisitors(); })
        Text('主页访客')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.tc('#111111'))
          .margin({ left: 10 })
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 12, right: 16, top: 10, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      if (this.visitorLoading && !this.visitorLoaded) {
        Column() {
          LoadingProgress().width(28).height(28)
          Text('正在加载访客信息…').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.visitorError !== '' && !this.visitorLoaded) {
        Column() {
          Text(this.visitorError).fontSize(13).fontColor(this.tc('#D93025')).textAlign(TextAlign.Center)
          Text('点击重试')
            .fontSize(13)
            .fontColor(this.accentInk())
            .margin({ top: 10 })
            .onClick(() => {
              this.visitorReqSeq = this.visitorReqSeq + 1;
              this.loadVisitors(this.visitorReqSeq);
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        List() {
          ListItem() {
            Column() {
              Row() {
                Column() {
                  Text(String(this.visitorTodayCount()))
                  .fontSize(30)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.tc('#111111'))
                Text('今日访客').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              Blank()
              if (this.visitorLatest() !== null) {
                Column() {
                  Stack() { this.UserAvatar(this.visitorLatestAvatar(), this.visitorLatestName(), 50) }
                    .onClick((e: ClickEvent) => { this.openUser(this.visitorLatestUsername(), this.visitorLatestName(), this.visitorLatestAvatar(), e.target.area); })
                  Text(this.visitorLatestName())
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.tc('#111111'))
                    .margin({ top: 6 })
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width(76)
                    .textAlign(TextAlign.Center)
                  Text('最近访客').fontSize(10).fontColor(this.tc('#999999')).margin({ top: 1 })
                }
                .alignItems(HorizontalAlign.Center)
              } else {
                Text('今日暂无访客').fontSize(13).fontColor(this.tc('#999999'))
              }
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor(this.pc('#F5F5F7', '#222225'))
            .alignItems(VerticalAlign.Center)

            if (this.visitorLatest() !== null) {
              Row() {
                Stack() { this.UserAvatar(this.visitorLatestAvatar(), this.visitorLatestName(), 42) }
                  .onClick((e: ClickEvent) => { this.openUser(this.visitorLatestUsername(), this.visitorLatestName(), this.visitorLatestAvatar(), e.target.area); })
                Column() {
                  Text(this.visitorLatestName())
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.tc('#111111'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (this.visitorLatestBio() !== '') {
                    Text(this.visitorLatestBio())
                      .fontSize(12)
                      .fontColor(this.tc('#888888'))
                      .margin({ top: 3 })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 10 })
                Text('查看主页')
                  .fontSize(12)
                  .fontColor(this.accentInk())
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .borderRadius(14)
                  .backgroundColor(this.pc('#EAF2FF', '#1E2A3D'))
              }
              .width('100%')
              .padding(12)
              .margin({ top: 10 })
              .borderRadius(16)
              .backgroundColor(this.cardBg())
              .border({ width: 1, color: this.cardBorder() })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.openUser(this.visitorLatestUsername(), this.visitorLatestName());
              })
            }

            Row() {
              Text('本机记录').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
              Blank()
              if (this.visitorHistory.length > 0) {
                Text('共 ' + String(this.visitorHistory.length) + ' 位')
                  .fontSize(12)
                  .fontColor(this.tc('#999999'))
              }
            }
            .width('100%')
            .margin({ top: 20, bottom: 8 })

            if (this.visitorHistory.length === 0) {
              Text('暂无更多访客记录')
                .fontSize(13)
                .fontColor(this.tc('#999999'))
                .width('100%')
                .padding({ top: 18, bottom: 18 })
            } else {
              ForEach(this.visitorHistory, (rec: VisitorRecordUi) => {
                Row() {
                  Stack() { this.UserAvatar(rec.avatarUrl, rec.screenName, 40) }
                    .onClick((e: ClickEvent) => { this.openUser(rec.username, rec.screenName, rec.avatarUrl, e.target.area); })
                  Column() {
                    Text(rec.screenName !== '' ? rec.screenName : '即友')
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.tc('#111111'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(rec.bio !== '' ? rec.bio : '最近来看过你的主页')
                      .fontSize(12)
                      .fontColor(this.tc('#888888'))
                      .margin({ top: 2 })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                  .margin({ left: 10 })
                  Text('记录于 ' + this.visitorTimeText(rec.recordedAt))
                    .fontSize(11)
                    .fontColor(this.tc('#AAAAAA'))
                }
                .width('100%')
                .padding({ top: 10, bottom: 10, left: 4, right: 4 })
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.openUser(rec.username, rec.screenName);
                })
              }, (rec: VisitorRecordUi) => 'visitor_' + rec.id + '_' + rec.username)
            }

            Text('今日人数和最近访客由服务端提供。本机仅在最近访客变化时记录，时间表示本机发现时间，实际访问时间未知。')
              .fontSize(11)
              .lineHeight(17)
              .fontColor(this.tc('#AAAAAA'))
              .margin({ top: 14, bottom: 28 })
              .width('100%')
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 6 })
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .transition(this.slideXTransition())
  }

  private albumUrls(thumbnails: boolean = false): string[] {
    const urls: string[] = [];
    for (const post of this.myPosts) {
      for (let i = 0; i < post.imageUrls.length; i++) {
        const url = post.imageUrls[i];
        if (!url) { continue; }
        const thumb = post.thumbnailUrls?.[i];
        urls.push(thumbnails && thumb ? thumb : url);
      }
    }
    return urls;
  }

  private personalTopics(): TopicUi[] {
    const topics = this.recentTopics.slice();
    const seen = new Set<string>(topics.map((t: TopicUi) => t.id));
    for (const post of this.myPosts) {
      if (post.topicId && post.topicName && !seen.has(post.topicId)) {
        seen.add(post.topicId);
        topics.push({ id: post.topicId, content: post.topicName, briefIntro: '', followersCount: 0, postsCount: 0 });
      }
    }
    return topics;
  }

  private albumRows(): AlbumRow[] {
    const urls = this.albumUrls();
    const thumbs = this.albumUrls(true);
    const rows: AlbumRow[] = [];
    for (let i = 0; i < urls.length;) {
      const count = urls.length - i === 4 ? 2 : Math.min(3, urls.length - i);
      rows.push({ first: i, images: urls.slice(i, i + count), thumbs: thumbs.slice(i, i + count) });
      i += count;
    }
    return rows;
  }

  @Builder
  AlbumLine(row: AlbumRow) {
    Row({ space: 2 }) {
      ForEach(row.images, (url: string, slot: number) => {
        Stack() {
          AlbumImage({ url: url, thumb: row.thumbs[slot] })
        }.layoutWeight(1).aspectRatio(row.images.length === 1 ? 1.6 : 1)
          .backgroundColor(this.pc('#F1F2F4', '#252528')).clip(true).borderRadius(3)
          .accessibilityText('查看第' + (row.first + slot + 1) + '张图片')
          .id(this.imgKey('album', 'mine', row.first + slot))
          .priorityGesture(LongPressGesture({ duration: 400 }).onAction(() => { this.confirmPhotoSave(url); }))
          .onClick(() => {
            const index = row.first + slot;
            this.openFromThumb(url, this.imgKey('album', 'mine', index),
              this.albumUrls(), index, 'album_mine', this.albumUrls(true));
          })
      }, (url: string, slot: number) => JSON.stringify([row.first + slot, url, row.thumbs[slot]]))
    }.width('100%').padding({ left: 12, right: 12, bottom: 2 })
      .translate({ x: this.sectionOffset }).opacity(this.sectionOpacity)
  }

  private selectMeSection(index: number): void {
    if (index === this.meSection || index < 0 || index > 2) { return; }
    this.blurInput();
    const previous = this.meSection;
    const direction = index > previous ? 1 : -1;
    const current = Math.max(0, this.readOffset(this.meScroller));
    this.sectionPositions[previous] = current;
    // 虚拟列表用估算高度计算总偏移。记住屏幕上缘所在行和行内距离，避免重新测量时跳动。
    this.sectionRows[previous] = -1;
    try {
      const row = this.meScroller.getItemIndex(32, this.statusInset + 1);
      if (row > 0) {
        const rect = this.meScroller.getItemRect(row);
        if (rect.height > 0) {
          this.sectionRows[previous] = row;
          this.sectionInsets[previous] = this.statusInset - rect.y;
        }
      }
    } catch (_) {}
    const target = this.sectionPositions[index] < 0 ? current : this.sectionPositions[index];
    const seq = ++this.sectionEpoch;
    this.meSection = index;
    this.sectionOffset = this.animEnabled ? 44 * direction : 0;
    this.sectionOpacity = this.animEnabled ? 0.35 : 1;
    if (this.animEnabled) {
      this.getUIContext().postFrameCallback(new NextFrame(() => {
        if (seq !== this.sectionEpoch) { return; }
        this.getUIContext().animateTo({ duration: 270, curve: Curve.FastOutSlowIn }, () => {
          this.sectionOffset = 0;
          this.sectionOpacity = 1;
        });
      }));
    }
    // 列表内容替换后再定位。首次进入沿用当前高度，返回时恢复对应分栏的位置。
    this.getUIContext().postFrameCallback(new NextFrame(() => {
      if (seq !== this.sectionEpoch || this.meSection !== index) { return; }
      try {
        const row = this.sectionRows[index];
        if (row > 0) {
          this.meScroller.scrollToIndex(row, false, ScrollAlign.START,
            { extraOffset: LengthMetrics.vp(this.sectionInsets[index]) });
        } else {
          this.meScroller.scrollTo({ xOffset: 0, yOffset: target, animation: false });
        }
      } catch (_) {}
    }));
    this.resetBar();
    if (index !== 2) { this.schedulePaging(); }
  }

  @Builder
  MeTabLabel(title: string, section: number) {
    Column({ space: 5 }) {
      Text(title).width('100%').textAlign(TextAlign.Center).maxLines(1)
        .fontSize(16).minFontSize(12).maxFontSize(16).maxFontScale(1.3)
        .fontWeight(this.meSection === section ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.meSection === section ? this.tc('#111111') : this.tc('#888888'))
      Row().width(26).height(3).borderRadius(2).backgroundColor(this.accentBg())
        .scale({ x: this.meSection === section ? 1 : 0, y: 1 })
        .animation({ duration: this.animEnabled ? 230 : 0, curve: Curve.EaseOut })
    }.width('100%').height(54).justifyContent(FlexAlign.Center)
  }

  @Builder
  MeSections() {
    Tabs({ index: this.meSection, barPosition: BarPosition.Start }) {
      TabContent() {}.tabBar(this.MeTabLabel('动态', 0))
      TabContent() {}.tabBar(this.MeTabLabel('相册', 1))
      TabContent() {}.tabBar(this.MeTabLabel('收藏', 2))
    }.width('100%').height(56).barHeight(54).barMode(BarMode.Fixed).scrollable(false)
      .animationDuration(this.animEnabled ? 160 : 0)
      .onChange((index: number) => { this.selectMeSection(index); })
    Divider().strokeWidth(0.5).color(this.pc('#ECEEF0', '#343A3A')).margin({ bottom: 10 })
  }

  @Builder
  SavedRow(item: PostUi) {
    Column({ space: 9 }) {
      Row({ space: 10 }) {
        Stack() { this.UserAvatar(item.avatarUrl || '', item.authorName || '即友', 36) }
          .onClick((e: ClickEvent) => { this.openUser(item.authorUsername, item.authorName, item.avatarUrl, e.target.area); })
        Text(item.authorName || '即友').fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(this.tc('#111111')).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        this.BookmarkButton(item)
      }.width('100%')
      if (item.content || item.targetContent || item.linkTitle || !item.savedPreviewUrls?.length) {
        Text(item.content || item.targetContent || item.linkTitle || '图片动态')
          .width('100%').fontSize(15).lineHeight(23).maxLines(4)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.tc('#333333'))
      }
      if (item.savedPreviewUrls?.length) {
        Row({ space: 6 }) {
          ForEach(item.savedPreviewUrls, (url: string) => {
            Image(url).layoutWeight(1).aspectRatio(item.savedPreviewUrls?.length === 1 ? 2.1 : 1)
              .objectFit(ImageFit.Cover).borderRadius(10)
              .backgroundColor(this.pc('#F1F2F4', '#252528')).draggable(false)
          }, (url: string) => url)
        }.width('100%')
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 14, right: 14, top: 10, bottom: 15 }).borderRadius(16)
      .backgroundColor(this.cardBg()).margin({ bottom: 12 })
      .onClick(() => {
        if (item.type === 'REPOST') { this.viewRepost(item.id, item); }
        else { this.openDetailById(item.id); }
      })
      .bindContextMenu(this.CopyPostMenu(item), ResponseType.LongPress)
  }

  private filteredBookmarks(): PostUi[] {
    const query = this.bookmarkQuery.trim().toLowerCase();
    if (!query) { return this.bookmarks; }
    return this.bookmarks.filter((item: PostUi) =>
      [item.authorName, item.content, item.targetContent, item.linkTitle].join(' ').toLowerCase().includes(query));
  }

  @Builder
  ProfileTag(label: string) {
    Text(label).fontSize(12).fontColor(this.accentInk()).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      .constraintSize({ maxWidth: '96%' }).padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .backgroundColor(this.accentSoftBg()).borderRadius(14).margin({ right: 6, top: 6 })
  }

  @Builder
  MeView() {
    Refresh({ refreshing: this.meRefreshing }) {
    List({ scroller: this.meScroller }) {
      ListItem() {
        Column() {
          if (!this.profileLoaded) {
            Row() {
              if (!this.offline && this.profileError) {
                Button('重新加载资料').onClick(() => { this.refreshProfile(); })
              } else {
                LoadingProgress().width(24).height(24)
                Text('正在加载资料…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
              }
              Blank()
              this.GlassButton($r('sys.symbol.gearshape'), '设置', () => { this.screen = 'settings'; })
            }.width('100%')
          } else {
            Row() {
              this.UserAvatar(this.profile.avatarUrl, this.profile.screenName, 64)
              Column() {
                Text(this.profile.screenName).fontSize(18).fontWeight(FontWeight.Bold)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .fontColor(this.tc('#111111'))
                if (!this.hiddenProfile.includes('即刻号') && this.displayHandle(this.profile.username, this.profile.id) !== '') {
                  Text(this.displayHandle(this.profile.username, this.profile.id))
                    .fontSize(12).fontColor(this.tc('#999999')).margin({ top: 2 })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 12, right: 8 }).layoutWeight(1)
              this.GlassButton($r('sys.symbol.gearshape'), '设置', () => { this.screen = 'settings'; })
            }
            .width('100%')

            if (!this.hiddenProfile.includes('个人简介') && this.profile.bio) {
              Text(this.profile.bio).fontSize(14).lineHeight(22)
                .fontColor(this.tc('#555555')).margin({ top: 10 }).width('100%')
            }
            Flex({ wrap: FlexWrap.Wrap }) {
              if (!this.hiddenProfile.includes('认证信息') && this.profile.verified) {
                this.ProfileTag(this.profile.verifiedText || '已认证')
              }
              if (!this.hiddenProfile.includes('所在地') && (this.profileFields[2] || this.profile.location)) {
                this.ProfileTag(this.profileFields[2] || this.profile.location || '')
              }
              if (!this.hiddenProfile.includes('加入时间') && this.profile.joined) {
                this.ProfileTag(this.profile.joined + ' 加入')
              }
              if (!this.hiddenProfile.includes('兴趣爱好') && this.profileFields[3]) { this.ProfileTag(this.profileFields[3]) }
            }.width('100%').margin({ top: 4 })
            if (!this.hiddenProfile.includes('主页访客')) {
            // 主页访客入口：今日访客数 + 最近访客，点击查看访客页
            Row() {
              Stack({ alignContent: Alignment.Center }) {
                SymbolGlyph($r('sys.symbol.eye'))
                  .fontSize(18)
                  .fontColor([this.accentInk()])
              }
              .width(34)
              .height(34)
              .borderRadius(17)
              .backgroundColor(this.accentSoftBg())
              Column() {
                Text('主页访客').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
                Text(this.visitSummaryText()).fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .margin({ left: 10 })
              .alignItems(HorizontalAlign.Start)
              if (this.visitorLatest() !== null) {
                this.UserAvatar(this.visitorLatestAvatar(), this.visitorLatestName(), 28)
              }
              SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(16)
                .fontColor([this.tc('#BBBBBB')])
                .margin({ left: 6 })
            }
            .width('100%')
            .padding({ left: 12, right: 10, top: 10, bottom: 10 })
            .margin({ top: 12 })
            .borderRadius(16)
            .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
            .backgroundBlurStyle(this.surfaceBlur()).systemMaterial(this.surfaceMaterial(this.darkNow(), true))
            .border({ width: 1, color: this.barBorder() })
            .shadow({ radius: 14, color: this.cardShadow(), offsetY: 4 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => { this.openVisitors(); })
            }

            Row() {
              Column() {
                Text(String(this.profile.followingCount)).fontSize(17).fontWeight(FontWeight.Bold)
                  .fontColor(this.tc('#111111'))
                Text('关注').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
              }
              .layoutWeight(1)
              .onClick(() => {
                this.openUserList('following', this.myUsername(), '我的关注');
              })
              Column() {
                Text(String(this.profile.followerCount)).fontSize(17).fontWeight(FontWeight.Bold)
                  .fontColor(this.tc('#111111'))
                Text('粉丝').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
              }
              .layoutWeight(1)
              .onClick(() => {
                this.openUserList('follower', this.myUsername(), '我的粉丝');
              })
              Column() {
              Text(this.postCountText(this.profilePostTotal, this.myPosts.length, this.myPostsHasMore,
                this.myPostsFailed || this.myPostsLoading || !this.myPostsLoaded)).fontSize(17).fontWeight(FontWeight.Bold)
                  .fontColor(this.tc('#111111'))
                Text('动态').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
              }
              .layoutWeight(1)
            }
            .width('100%')
            .margin({ top: 16 })
          }

          Column() {
            this.MeSections()
            Column() {
            if (this.meSection === 2) {
              if (this.bookmarks.length > 0) {
                Search({ placeholder: '搜索作者、正文或链接标题', value: this.bookmarkQuery })
                  .height(42).margin({ bottom: 8 }).fontColor(this.tc('#111111'))
                  .onChange((value: string) => { this.bookmarkQuery = value; })
                Text('已收藏 ' + this.bookmarks.length + ' / 100').fontSize(12).fontColor(this.tc('#888888'))
                  .width('100%').margin({ bottom: 6 })
              }
              if (!this.filteredBookmarks().length) {
                Text(this.bookmarks.length ? '没有匹配的收藏' : '点按动态下方的书签，即可在这里查看收藏')
                  .fontSize(14).fontColor(this.tc('#888888')).width('100%').textAlign(TextAlign.Center).padding(22)
              }
            } else if (this.myPostsLoading && !this.myPosts.length) {
              LoadingProgress().width(24).height(24).margin(12)
            } else if (this.myPostsFailed && !this.myPosts.length) {
              Button('重新加载').onClick(() => { this.loadMoreMyPosts(); })
            } else if (this.meSection === 1 && !this.albumUrls().length) {
              Text(this.myPostsHasMore ? '正在查找图片…' : '暂无图片').fontSize(14).fontColor(this.tc('#888888'))
                .width('100%').textAlign(TextAlign.Center).padding(22)
            } else if (this.meSection === 0 && !this.myPosts.length) {
              Text(this.myPostsLoaded ? '还没有发布过动态' : '稍后再试').fontSize(14)
                .fontColor(this.tc('#888888')).width('100%').textAlign(TextAlign.Center).padding(22)
            }
            }.width('100%').translate({ x: this.sectionOffset }).opacity(this.sectionOpacity)
          }.width('100%').margin({ top: 12 })
        }.width('100%').padding({ left: 16, right: 16, top: 16 }).alignItems(HorizontalAlign.Start)
      }

      if (this.meSection === 1) {
        Repeat<AlbumRow>(this.albumRows()).each((row: RepeatItem<AlbumRow>) => {
          ListItem() { this.AlbumLine(row.item) }
        }).key((row: AlbumRow) => JSON.stringify(row)).virtualScroll()
      } else if (this.meSection === 2) {
        ForEach(this.filteredBookmarks(), (item: PostUi) => {
          ListItem() {
            Column() { this.SavedRow(item) }.width('100%').padding({ left: 16, right: 16 })
              .translate({ x: this.sectionOffset }).opacity(this.sectionOpacity)
          }
          .onVisibleAreaChange([0], (visible: boolean) => {
            if (visible) { this.fillSavedPhotos(item); }
          })
        }, (item: PostUi) => JSON.stringify([item.id, item.avatarUrl, item.savedPreviewUrls]))
      } else if (this.myPosts.length > 0) {
        LazyForEach(this.myPostsSource, (item: PostUi) => {
          ListItem() {
            Column() {
              this.PostCard(item, 'me')
            }
            .width('100%').translate({ x: this.sectionOffset }).opacity(this.sectionOpacity)
            .padding({ left: 16, right: 16 })
            .margin({ bottom: 10 })
          }
        }, (item: PostUi) => 'me_' + this.myPostsSource.key(item.id))
      }

      if (this.meSection !== 2 && this.myPosts.length > 0) {
        ListItem() {
          Row() {
            if (this.myPostsLoadingMore || this.myPostsLoading || (this.myPostsHasMore && !this.myPostsFailed)) {
              LoadingProgress().width(18).height(18)
              Text('加载中…').fontSize(12).fontColor(this.tc('#999999')).margin({ left: 8 })
            } else if (this.myPostsFailed) {
              Button('重新加载').height(36).fontSize(13)
                .backgroundColor(this.accentSoftBg()).fontColor(this.accentInk())
                .onClick(() => { this.loadMoreMyPosts(); })
            } else {
              Text('没有更多了').fontSize(12).fontColor(this.tc('#AAAAAA'))
            }
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ top: 4, bottom: 16 })
        }
      }

      ListItem() {
        Text('此客户端为第三方学习项目，与即刻官方无关；接口可能随官方更新失效。')
          .fontSize(11).fontColor(this.tc('#AAAAAA')).margin({ top: 6, bottom: 24 })
          // 空分栏也允许资料栏滑出，让切换栏留在屏幕内。
          .padding({ left: 16, right: 16, bottom: (this.meSection === 2 && !this.filteredBookmarks().length) ||
            (this.meSection === 1 && !this.albumUrls().length) || (this.meSection === 0 && !this.myPosts.length) ?
            Math.max(0, this.pageHeight - this.statusInset - this.gestureInset - 324) : 0 }).width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .contentStartOffset(this.statusInset)
    .contentEndOffset(104 + this.gestureInset)
    .edgeEffect(EdgeEffect.Spring)
        .onScrollStart(() => { this.barScrolling(3, true); })
        .onScrollStop(() => { this.barScrolling(3, false); })
      .onScrollIndex((_first: number, last: number) => { this.nearProfileEnd(last, true); })
      .onReachEnd(() => { this.nearProfileEnd(this.myPosts.length, true); })
    }
    .width('100%')
    .height('100%')
    .refreshOffset(64 + this.statusInset)
    .onRefreshing(() => { this.refreshMe(); })
    .priorityGesture(PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
      .onActionEnd((event: GestureEvent) => {
        if (Math.abs(event.offsetX) > Math.abs(event.offsetY) * 1.4 &&
          (Math.abs(event.offsetX) > 58 || Math.abs(event.velocityX) > 550)) {
          this.selectMeSection(this.meSection + (event.offsetX < 0 ? 1 : -1));
        }
      }))
    .transition(this.tabTransition())
  }

  private areaNumber(value: Length): number {
    if (typeof value === 'number') {
      return value as number;
    }
    if (typeof value === 'string') {
      return parseFloat(value as string);
    }
    return 0;
  }

  private openFromThumb(src: ResourceStr, key: string, urls: string[] = [], index: number = 0,
    group: string = '', thumbs: string[] = []): void {
    const one: string = typeof src === 'string' ? src : '';
    this.previewRatios = [];
    this.previewUrls = urls.length > 0 ? urls.slice() : [one];
    this.previewThumbs = thumbs.length > 0 ? thumbs.slice() : [];
    this.previewIndex = index;
    this.previewGroup = group !== '' ? group : key;
    this.previewZoom = 1;
    this.previewPanX = 0;
    this.previewPanY = 0;
    this.previewDragX = 0;
    this.previewDragY = 0;
    this.openPreview(src, key);
  }

  // 进出都读取当前缩略图，避免翻页和列表复用后沿用旧坐标。窗口为 px，舞台为安全区内的 vp。
  private targetTransform(key: string): number[] {
    const fallback: number[] = [0.94, 0, 0];
    const w = this.pageWidth;
    const h = this.pageHeight - this.statusInset - this.gestureInset;
    if (w <= 1 || h <= 1 || !key) { return fallback; }
    try {
      const ui = this.getUIContext();
      const rect = ui.getComponentUtils().getRectangleById(key);
      const width = ui.px2vp(rect.size.width);
      const height = ui.px2vp(rect.size.height);
      const cx = ui.px2vp(rect.windowOffset.x) + width / 2 - this.pageOriginX;
      const cy = ui.px2vp(rect.windowOffset.y) + height / 2 - this.pageOriginY - this.statusInset;
      if (width > 1 && height > 1 && cx > 0 && cx < w && cy > 0 && cy < h) {
        return [Math.min(1, width / w), cx - w / 2, cy - h / 2];
      }
    } catch (err) {
      // 相册中未挂载的虚拟行没有可用的返回目标。
    }
    return fallback;
  }

  // 只渲染当前图片及相邻两张，左右滑动时邻居已提前加载，保证跟手连续
  private previewWindow(): number[] {
    const list: number[] = [];
    for (let i = this.previewIndex - 1; i <= this.previewIndex + 1; i++) {
      if (i >= 0 && i < this.previewUrls.length) {
        list.push(i);
      }
    }
    return list;
  }

  private previewThumbAt(index: number): string {
    if (index >= 0 && index < this.previewThumbs.length && this.previewThumbs[index] !== '') {
      return this.previewThumbs[index];
    }
    if (index >= 0 && index < this.previewUrls.length) {
      return this.previewUrls[index];
    }
    return '';
  }

  private previewStripPad(): number {
    const n: number = this.previewUrls.length;
    if (n <= 0) { return 12; }
    const content: number = n * 44 + (n - 1) * 8;
    return Math.max(12, (this.pageWidth - content) / 2);
  }

  private previewStripOffset(index: number): number {
    const n: number = this.previewUrls.length;
    const content: number = n * 44 + (n - 1) * 8;
    const pad: number = this.previewStripPad();
    if (content + pad * 2 <= this.pageWidth) { return 0; }
    const center: number = pad + index * (44 + 8) + 22;
    const maxOffset: number = Math.max(0, content + pad * 2 - this.pageWidth);
    return Math.max(0, Math.min(maxOffset, center - this.pageWidth / 2));
  }

  private scrollPreviewStrip(index: number, animated: boolean): void {
    const offset: number = this.previewStripOffset(index);
    try {
      this.previewStripScroller.scrollTo({ xOffset: offset, yOffset: 0, animation: animated });
    } catch (err) {
    }
  }

  private openPreview(src: ResourceStr, key: string): void {
    const t: number[] = this.targetTransform(key);
    this.previewSrc = src;
    this.previewKey = key;
    this.pendingPreviewIndex = -1;
    this.previewPullX = 0;
    this.heroAlpha = 0;
    this.previewClosing = false;
    this.heroScale = t[0];
    this.heroX = t[1];
    this.heroY = t[2];
    this.previewZoom = 1;
    this.previewPanX = 0;
    this.previewPanY = 0;
    this.previewDragX = 0;
    this.previewDragY = 0;
    this.backdropAlpha = 0;
    this.previewOpen = true;
    this.updateSystemBars();
    const sequence = ++this.previewSequence;
    if (!this.animEnabled) {
      this.revealPreview();
      return;
    }
    this.getUIContext().postFrameCallback(new NextFrame(() => {
      if (!this.previewOpen || this.previewClosing || this.previewSequence !== sequence) {
        return;
      }
      this.scrollPreviewStrip(this.previewIndex, false);
      this.getUIContext().animateTo({ duration: 360, curve: curves.interpolatingSpring(0, 1, 360, 32) }, () => {
        this.revealPreview();
      });
    }));
  }

  private revealPreview(): void {
    this.heroAlpha = 1;
    this.heroScale = 1;
    this.heroX = 0;
    this.heroY = 0;
    this.backdropAlpha = 1;
  }

  private commitPreviewIndex(index: number): void {
    this.pendingPreviewIndex = -1;
    this.previewPullX = 0;
    this.revealPreview();
    this.previewIndex = index;
    this.previewKey = 'p_' + this.previewGroup + '_' + index;
    this.previewSrc = index >= 0 && index < this.previewUrls.length ? this.previewUrls[index] : '';
    this.previewDragX = 0;
    this.previewDragY = 0;
    this.previewZoom = 1;
    this.previewPanX = 0;
    this.previewPanY = 0;
    this.scrollPreviewStrip(index, this.animEnabled);
  }

  // 松手后回到原位（横向滑不够远或纵向下滑未过阈值）
  private springPreviewDrag(): void {
    this.getUIContext().animateTo({
      duration: this.animEnabled ? 200 : 0,
      curve: curves.interpolatingSpring(0, 1, 430, 38)
    }, () => {
      this.previewDragX = 0;
      this.previewDragY = 0;
      this.previewPullX = 0;
      this.backdropAlpha = 1;
    });
  }

  // 横向切换：先把当前页滑出/相邻页滑入，结束后无跳变地提交新下标
  private settlePreviewSwipe(target: number, width: number): void {
    const seq: number = ++this.previewSequence;
    this.pendingPreviewIndex = target;
    const endX: number = (this.previewIndex - target) * width;
    if (!this.animEnabled) {
      this.commitPreviewIndex(target);
      return;
    }
    this.getUIContext().animateTo({
      duration: 230,
      curve: Curve.FastOutSlowIn,
      onFinish: () => {
        if (seq !== this.previewSequence || !this.previewOpen || this.previewClosing) { return; }
        this.commitPreviewIndex(target);
      }
    }, () => {
      this.previewDragX = endX;
      this.previewDragY = 0;
    });
  }

  private previewJumpTo(index: number): void {
    if (!this.previewOpen || this.previewClosing || index < 0 || index >= this.previewUrls.length ||
      index === this.previewIndex) {
      return;
    }
    this.previewSequence++;
    this.commitPreviewIndex(index);
  }

  private resetPreviewZoom(animated: boolean = true): void {
    this.getUIContext().animateTo({
      duration: animated && this.animEnabled ? 150 : 0,
      curve: Curve.FastOutSlowIn
    }, () => {
      this.previewZoom = 1;
      this.previewPanX = 0;
      this.previewPanY = 0;
    });
  }

  private togglePreviewZoom(): void {
    if (!this.previewOpen || this.previewClosing || this.previewDragY > 2) {
      return;
    }
    if (this.previewZoom > 1.01) {
      this.resetPreviewZoom(true);
    } else {
      this.getUIContext().animateTo({ duration: this.animEnabled ? 170 : 0, curve: Curve.FastOutSlowIn }, () => {
        this.previewZoom = 2.2;
        this.previewPanX = 0;
        this.previewPanY = 0;
      });
    }
  }

  private recordPhotoSize(index: number, url: string, width: number, height: number): void {
    if (!this.previewOpen || this.previewClosing || this.previewUrls[index] !== url || width <= 0 || height <= 0) { return; }
    const ratio = height / width;
    if (!Number.isFinite(ratio) || this.previewRatios[index] === ratio) { return; }
    const values = this.previewRatios.slice();
    values[index] = ratio;
    this.previewRatios = values;
  }

  // 长图按屏宽排版。首尾为关闭按钮和底部选图条留出空间。
  private longPhotoHeight(index: number): number {
    const height = this.pageWidth * (this.previewRatios[index] || 0);
    const stage = this.pageHeight - this.statusInset - this.gestureInset;
    return height > stage && stage > 0 ? height + 58 + (this.previewUrls.length > 1 ? 84 : 12) : 0;
  }

  private applyPreviewPan(x: number, y: number): void {
    const w: number = this.pageWidth > 0 ? this.pageWidth : 360;
    const h: number = this.pageHeight > 0 ? this.pageHeight - this.statusInset - this.gestureInset : 800;
    const maxX: number = Math.max(0, w * (this.previewZoom - 1) / 2);
    const maxY: number = Math.max(0, h * (this.previewZoom - 1) / 2);
    this.previewPanX = Math.max(-maxX, Math.min(maxX, x));
    const longHeight = this.longPhotoHeight(this.previewIndex);
    this.previewPanY = longHeight > 0 ? Math.max(h - longHeight * this.previewZoom, Math.min(0, y)) :
      Math.max(-maxY, Math.min(maxY, y));
  }

  private settlePreviewZoom(): void {
    if (this.previewZoom <= 1.01) {
      this.resetPreviewZoom(true);
      return;
    }
    const nx: number = this.previewPanX;
    const ny: number = this.previewPanY;
    this.applyPreviewPan(nx, ny);
    if (this.previewPanX !== nx || this.previewPanY !== ny) {
      const fx: number = this.previewPanX;
      const fy: number = this.previewPanY;
      this.getUIContext().animateTo({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn }, () => {
        this.previewPanX = fx;
        this.previewPanY = fy;
      });
    }
  }

  private photoPromptOpen: boolean = false;

  private async confirmPhotoSave(url: string): Promise<void> {
    if (!url || this.photoPromptOpen) { return; }
    this.photoPromptOpen = true;
    const epoch = this.sessionEpoch;
    try {
      const choice = await this.getUIContext().getPromptAction().showDialog({
        title: '保存这张照片？', message: '照片将保存到系统相册。',
        buttons: [{ text: '取消', color: this.tc('#666666') }, { text: '保存到相册', color: this.accentInk() }]
      });
      if (choice.index === 1 && epoch === this.sessionEpoch) { await this.savePreviewImage(url); }
    } catch (_) {
      // 返回或点遮罩取消。
    } finally { this.photoPromptOpen = false; }
  }

  private async savePreviewImage(url: string): Promise<void> {
    if (!isWebAddress(url)) {
      this.toast('仅支持保存网络图片');
      return;
    }
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const req: http.HttpRequest = http.createHttp();
      let resp: http.HttpResponse;
      try {
        resp = await req.request(url, {
          method: http.RequestMethod.GET, expectDataType: http.HttpDataType.ARRAY_BUFFER,
          connectTimeout: 15000, readTimeout: 15000
        });
      } finally { req.destroy(); }
      if (resp.responseCode !== 200 || resp.result === undefined) {
        this.toast('保存失败，请稍后重试');
        return;
      }
      try {
        const at: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
        await at.requestPermissionsFromUser(ctx, ['ohos.permission.WRITE_IMAGEVIDEO']);
      } catch (permErr) {
      }
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(ctx);
      const asset = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg');
      const file = await fs.open(asset, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
      try { await fs.write(file.fd, resp.result as ArrayBuffer); } finally { await fs.close(file); }
      this.toast('已保存到相册');
    } catch (err) {
      this.toast('保存失败，请检查相册权限');
    }
  }

  private finishPreview(seq: number): void {
    if (!this.previewClosing || seq !== this.previewSequence) { return; }
    if (this.previewExitTimer !== -1) { clearTimeout(this.previewExitTimer); }
    this.previewExitTimer = -1;
    this.heroAlpha = 0;
    this.pendingPreviewIndex = -1;
    this.previewPullX = 0;
    this.previewOpen = false;
    this.previewClosing = false;
    this.heroScale = 1;
    this.heroX = 0;
    this.heroY = 0;
    this.previewZoom = 1;
    this.previewPanX = 0;
    this.previewPanY = 0;
    this.previewDragX = 0;
    this.previewDragY = 0;
    this.backdropAlpha = 0;
    this.updateSystemBars();
  }

  private closePreview(): void {
    if (!this.previewOpen || this.previewClosing) {
      return;
    }
    this.previewClosing = true;
    const seq = ++this.previewSequence;
    if (this.pendingPreviewIndex >= 0) {
      this.commitPreviewIndex(this.pendingPreviewIndex);
    }
    if (!this.animEnabled) { this.finishPreview(seq); return; }
    // 动画被系统中断时也要移除透明的全屏手势层。
    this.previewExitTimer = setTimeout(() => { this.finishPreview(seq); }, 480);
    const t: number[] = this.targetTransform(this.previewKey);
    // 先收拢到缩略图附近再交接画面，避免途中同时看到大小两张半透明的照片。
    this.getUIContext().animateTo({ duration: 140, delay: 150, curve: Curve.EaseInOut }, () => {
      this.heroAlpha = 0;
    });
    // 缩放与平移同时复原，避免松手后先跳回中心。
    this.getUIContext().animateTo({
      duration: 310,
      curve: Curve.FastOutSlowIn,
      onFinish: () => { this.finishPreview(seq); }
    }, () => {
      this.backdropAlpha = 0;
      this.previewPullX = 0;
      this.heroScale = this.longPhotoHeight(this.previewIndex) ? 0.94 : t[0];
      this.heroX = this.longPhotoHeight(this.previewIndex) ? 0 : t[1];
      this.heroY = this.longPhotoHeight(this.previewIndex) ? 0 : t[2];
      this.previewZoom = 1;
      this.previewPanX = 0;
      if (!this.longPhotoHeight(this.previewIndex)) { this.previewPanY = 0; }
      this.previewDragX = 0;
      this.previewDragY = 0;
    });
  }

  @Builder
  ImageViewer() {
    Stack() {
      // 图片舞台：整层负责从缩略图位置放大/缩回；只渲染当前及相邻两张，提前加载邻居保证滑动连续
      Stack() {
        ForEach(this.previewWindow(), (i: number) => {
          Stack() {
            if (this.previewThumbAt(i) !== this.previewUrls[i]) {
              Image(this.previewThumbAt(i))
                .width('100%').height('100%')
                .objectFit(ImageFit.Contain)
                .opacity(0.92)
                .draggable(false)
            }
            Image(this.previewUrls[i])
              .width('100%').height('100%')
              .objectFit(ImageFit.Contain)
              .draggable(false)
              .onComplete((event) => {
                if (event) { this.recordPhotoSize(i, this.previewUrls[i], event.width, event.height); }
              })
          }
          .width('100%').height(this.longPhotoHeight(i) || '100%')
          .padding({ top: this.longPhotoHeight(i) ? 58 : 0,
            bottom: this.longPhotoHeight(i) ? (this.previewUrls.length > 1 ? 84 : 12) : 0 })
          .position({ x: (i - this.previewIndex) * this.pageWidth + this.previewDragX, y: 0 })
          .scale({
            x: i === this.previewIndex ? this.previewZoom : 1,
            y: i === this.previewIndex ? this.previewZoom : 1,
            centerY: this.longPhotoHeight(i) ? '0%' : '50%'
          })
          .translate({
            x: i === this.previewIndex ? this.previewPanX : 0,
            y: i === this.previewIndex ? this.previewPanY : 0
          })
        }, (i: number) => 'pv_stage_' + i + '_' + this.previewUrls[i])
      }
      .width('100%').height('100%')
      .borderRadius(26 * (1 - this.heroAlpha) + Math.min(22, Math.abs(this.previewDragY) / 6))
      .clip(true)
      .opacity(this.heroAlpha)
      .scale({ x: this.heroScale * (1 - Math.min(0.3, Math.abs(this.previewDragY) / 800)),
        y: this.heroScale * (1 - Math.min(0.3, Math.abs(this.previewDragY) / 800)) })
      .rotate({ angle: Math.max(-3, Math.min(3, this.previewPullX / 18)) })
      .translate({ x: this.heroX + this.previewPullX, y: this.heroY + this.previewDragY })
      // 滑动和单击互斥，防止横向翻图松手时也触发关闭。
      .gesture(GestureGroup(GestureMode.Exclusive,
        PanGesture({ fingers: 1, distance: 4 })
          .onActionStart(() => {
            this.previewPanStartX = this.previewPanX;
            this.previewPanStartY = this.previewPanY;
            this.previewDragStartX = this.previewDragX;
            this.previewGestureMode = '';
          })
          .onActionUpdate((event: GestureEvent) => {
            if (this.previewClosing) { return; }
            if (this.previewZoom > 1.01) {
              this.previewGestureMode = 'pan';
              this.applyPreviewPan(this.previewPanStartX + event.offsetX, this.previewPanStartY + event.offsetY);
              return;
            }
            const dx: number = event.offsetX;
            const dy: number = event.offsetY;
            if (this.previewGestureMode === '') {
              if (Math.abs(dx) < 4 && Math.abs(dy) < 4) { return; }
              this.previewGestureMode = Math.abs(dx) >= Math.abs(dy) ? 'swipe' : 'dismiss';
            }
            if (this.previewGestureMode === 'dismiss' && this.longPhotoHeight(this.previewIndex) &&
              (this.previewPanStartY < -1 || dy < 0)) {
              this.previewGestureMode = 'read';
            }
            if (this.previewGestureMode === 'read') {
              this.applyPreviewPan(0, this.previewPanStartY + dy);
            } else if (this.previewGestureMode === 'swipe') {
              let nx: number = this.previewDragStartX + dx;
              const atStart: boolean = this.previewIndex <= 0 && nx > 0;
              const atEnd: boolean = this.previewIndex >= this.previewUrls.length - 1 && nx < 0;
              if (atStart || atEnd) { nx = nx * 0.28; }
              this.previewDragX = nx;
              this.previewDragY = 0;
            } else if (this.previewGestureMode === 'dismiss') {
              this.previewDragY = dy > 0 ? dy : dy * 0.22;
              this.previewPullX = dx * 0.5;
              this.backdropAlpha = Math.max(0.12, 1 - Math.abs(this.previewDragY) / 360);
            }
          })
          .onActionEnd((event: GestureEvent) => {
            if (this.previewClosing) { return; }
            if (this.previewZoom > 1.01) {
              this.previewGestureMode = '';
              this.settlePreviewZoom();
              return;
            }
            if (this.previewGestureMode === 'swipe') {
              const width: number = this.pageWidth > 0 ? this.pageWidth : 360;
              const dx: number = this.previewDragX;
              const vx: number = event.velocityX;
              let target: number = this.previewIndex;
              if (dx <= -width * 0.22 || vx < -520) {
                target = Math.min(this.previewUrls.length - 1, this.previewIndex + 1);
              } else if (dx >= width * 0.22 || vx > 520) {
                target = Math.max(0, this.previewIndex - 1);
              }
              if (target === this.previewIndex) {
                this.springPreviewDrag();
              } else {
                this.settlePreviewSwipe(target, width);
              }
            } else if (this.previewGestureMode === 'dismiss') {
              if (this.previewDragY > 110 || event.velocityY > 900) {
                this.closePreview();
              } else {
                this.springPreviewDrag();
              }
            } else {
              this.springPreviewDrag();
            }
            this.previewGestureMode = '';
          })
          .onActionCancel(() => {
            if (!this.previewClosing) {
              this.previewGestureMode = '';
              if (this.previewZoom <= 1.01) { this.springPreviewDrag(); }
            }
          }),
        LongPressGesture({ fingers: 1, duration: 550 })
          .onAction(() => {
            if (!this.previewClosing) { this.confirmPhotoSave(this.previewUrls[this.previewIndex]); }
          }),
        TapGesture({ count: 2, distanceThreshold: 8 }).onAction(() => { this.togglePreviewZoom(); }),
        TapGesture({ count: 1, distanceThreshold: 8 }).onAction(() => {
          if (this.previewZoom <= 1.01 && this.previewDragY <= 2) { this.closePreview(); }
        })
      ))
      .parallelGesture(PinchGesture({ fingers: 2 })
        .onActionStart(() => { this.previewZoomStart = this.previewZoom; })
        .onActionUpdate((event: GestureEvent) => {
          if (this.previewClosing) { return; }
          this.previewZoom = Math.max(1, Math.min(4, this.previewZoomStart * event.scale));
          if (this.previewZoom <= 1.01) {
            this.previewPanX = 0;
            this.previewPanY = 0;
          }
        })
        .onActionEnd(() => { if (!this.previewClosing) { this.settlePreviewZoom(); } })
        .onActionCancel(() => { if (!this.previewClosing) { this.settlePreviewZoom(); } }))

      // 图片序号：如 2 / 9
      if (this.previewUrls.length > 1) {
        Text(String(this.previewIndex + 1) + ' / ' + String(this.previewUrls.length))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .backgroundColor('#99000000')
          .borderRadius(14)
          .position({ left: 16, top: 14 })
          .translate({ y: -12 * (1 - this.backdropAlpha) })
          .opacity(this.backdropAlpha)
          .hitTestBehavior(HitTestMode.None)
      }

      // 关闭按钮
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.xmark'))
          .fontSize(17)
          .fontColor(['#FFFFFF'])
          .fontWeight(FontWeight.Medium)
      }
      .width(36).height(36).borderRadius(18)
      .backgroundColor('#99000000')
      .position({ right: 16, top: 12 })
      .translate({ y: -12 * (1 - this.backdropAlpha) })
      .opacity(this.backdropAlpha)
      .onClick(() => {
        this.closePreview();
      })

      // 底部：全部图片的缩略图条，当前图片稍微放大；原操作提示已移除
      if (this.previewUrls.length > 1) {
        List({ scroller: this.previewStripScroller, space: 8 }) {
          Repeat<string>(this.previewUrls).each((photo: RepeatItem<string>) => {
            ListItem() {
              Image(this.previewThumbAt(photo.index))
                .width(44).height(44)
                .objectFit(ImageFit.Cover)
                .backgroundColor('#303030').borderRadius(8)
                .opacity(photo.index === this.previewIndex ? 1 : 0.72)
                .border({ width: photo.index === this.previewIndex ? 2 : 0, color: '#FFFFFF' })
                .scale({ x: photo.index === this.previewIndex ? 1.16 : 1, y: photo.index === this.previewIndex ? 1.16 : 1 })
                .animation({ duration: this.animEnabled ? 260 : 0, curve: curves.interpolatingSpring(0, 1, 460, 30) })
            }.width(44).height(56).onClick(() => { this.previewJumpTo(photo.index); })
          }).key((url: string, i: number) => 'pv_thumb_' + i + '_' + url).virtualScroll()
        }
        .width('100%')
        .height(56)
        .position({ left: 0, bottom: 18 })
        .translate({ y: 18 * (1 - this.backdropAlpha) })
        .listDirection(Axis.Horizontal)
        .contentStartOffset(this.previewStripPad()).contentEndOffset(this.previewStripPad())
        .cachedCount(2)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .opacity(this.previewZoom > 1.01 ? 0 : this.backdropAlpha)
        .hitTestBehavior(this.previewZoom > 1.01 ? HitTestMode.None : HitTestMode.Default)
        .onAppear(() => {
          this.scrollPreviewStrip(this.previewIndex, false);
        })
      }
    }
    .width('100%')
    .height('100%')
    .clip(true)
  }
}