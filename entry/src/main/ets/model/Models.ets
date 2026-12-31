/**
 * 即刻 Web API 的原始数据类型（字段均可缺省，以接口实际返回为准）
 * 参考：open-jike/jike-sdk、dsh-jike（均来自公开的逆向成果）
 */

export interface ApiImage {
  picUrl?: string;
  middlePicUrl?: string;
  smallPicUrl?: string;
  thumbnailUrl?: string;
  width?: number;
  height?: number;
}

export interface ApiProfileVisitInfo {
  todayCount?: number;
  latestVisitor?: ApiUser | null;
}

export interface ApiUserStats {
  followingCount?: number;
  followedCount?: number;
  postCount?: number;
}

export interface UserFields {
  id?: string;
  username?: string;
  screenName?: string;
  nickname?: string;
  bio?: string;
  city?: string;
  province?: string;
  country?: string;
  verifyMessage?: string;
  createdAt?: string;
  briefIntro?: string;
  verified?: boolean;
  isVerified?: boolean;
  profileImageUrl?: string;
  storyStatus?: string;
  usernameSet?: boolean;
  followingCount?: number;
  followerCount?: number;
  followersCount?: number;
  postCount?: number;
  following?: boolean;
  statsCount?: ApiUserStats;
  profileVisitInfo?: ApiProfileVisitInfo | null;
}

export interface TopicFields {
  id?: string;
  content?: string;
  briefIntro?: string;
  followersCount?: number;
  postsCount?: number;
}

export interface ApiUser extends UserFields {
  avatarImage?: ApiImage;
}

export interface ApiTopic extends TopicFields {
  intro?: string;
  squarePicture?: ApiImage;
  pictureUrl?: string;
  subscribersCount?: number;
  subscribersDescription?: string;
}

export interface ApiLinkInfo {
  type?: string;
  coverUrl?: string;
  thumbnailUrl?: string;
  imageUrl?: string;
  originalUrl?: string;
  description?: string;
  summary?: string;
  image?: ApiImage;
  url?: string;
  title?: string;
  pictureUrl?: string;
  linkUrl?: string;
  source?: string;
}

export interface ApiVideo {
  highQualityUrl?: string;
  lowQualityUrl?: string;
  url720p?: string;
  url480p?: string;
  sourceUrl?: string;
  urls?: string[];
  url?: string;
  playUrl?: string;
  videoUrl?: string;
  mediaUrl?: string;
  mp4Url?: string;
  hlsUrl?: string;
  coverUrl?: string;
  type?: string;
  duration?: number;
  width?: number;
  height?: number;
  image?: ApiImage;
}

export interface ApiPostPinned {
  personalUpdate?: boolean;
}

export interface ApiPost {
  mentionUsers?: ApiUser[] | null;
  mentionedUsers?: ApiUser[] | null;
  mentions?: ApiUser[] | null;
  id?: string;
  type?: string;
  content?: string;
  createdAt?: string;
  actionTime?: string;
  pinned?: ApiPostPinned | null;
  likeCount?: number;
  commentCount?: number;
  repostCount?: number;
  shareCount?: number;
  liked?: boolean;
  user?: ApiUser | null;
  topic?: ApiTopic | null;
  pictures?: ApiImage[] | null;
  linkInfo?: ApiLinkInfo | null;
  urlsInText?: ApiLinkInfo[] | null;
  videoUrl?: string;
  target?: ApiPost | null;
  video?: ApiVideo | null;
  action?: string;
  users?: ApiUser[] | null;
  usernames?: string[] | null;
  targetUsers?: ApiUser[] | null;
  targetUsernames?: string[] | null;
}

export interface ApiComment {
  mentionUsers?: ApiUser[] | null;
  mentionedUsers?: ApiUser[] | null;
  targetUsers?: ApiUser[] | null;
  urlsInText?: ApiLinkInfo[] | null;
  pictures?: ApiImage[] | null;
  id?: string;
  content?: string;
  createdAt?: string;
  likeCount?: number;
  liked?: boolean;
  replyCount?: number;
  user?: ApiUser | null;
  target?: ApiPost | null;
  replies?: ApiComment[] | null;
}

export interface ApiNotificationActionItem {
  id?: string;
  type?: string;
  users?: ApiUser[] | null;
  usersCount?: number;
  content?: string;
  targetId?: string;
  targetType?: string;
}

export interface ApiNoticeReference {
  id?: string;
  content?: string;
  type?: string;
  status?: string;
  referenceImageUrl?: string;
}

export interface ApiNotification {
  id?: string;
  type?: string;
  createdAt?: string;
  content?: string;
  text?: string;
  user?: ApiUser | null;
  actors?: ApiUser[] | null;
  users?: ApiUser[] | null;
  target?: ApiPost | null;
  actionItem?: ApiNotificationActionItem | null;
  action?: string;
  referenceItem?: ApiNoticeReference | null;
}

/* ------------------------------------------------------------------ */
/* UI 层使用的模型                                                     */
/* ------------------------------------------------------------------ */

export interface PostUi {
  mentions?: Mention[];
  targetMentions?: Mention[];
  targetTopicId?: string;
  targetTopicName?: string;
  id: string;
  type: string;
  content: string;
  createdAt: string;
  timeText: string;
  authorName: string;
  authorUsername: string;
  avatarUrl: string;
  topicId: string;
  topicName: string;
  likeCount: number;
  commentCount: number;
  repostCount: number;
  liked: boolean;
  pinned: boolean;
  imageUrls: string[];
  imageAspects: number[];
  thumbnailUrls?: string[];
  targetThumbnailUrls?: string[];
  savedPreviewUrls?: string[];
  linkImage?: string;
  linkSource?: string;
  linkDescription?: string;
  videoUrl?: string;
  linkTitle: string;
  linkUrl: string;
  hasVideo?: boolean;
  videoCover?: string;
  targetId?: string;
  targetAuthorName: string;
  targetAuthorUsername?: string;
  targetAvatarUrl?: string;
  targetLinkUrl?: string;
  targetLinkTitle?: string;
  targetLinkImage?: string;
  targetLinkSource?: string;
  targetLikeCount?: number;
  targetCommentCount?: number;
  targetRepostCount?: number;
  videoSources?: string[];
  targetContent: string;
  targetImageUrls: string[];
}

export interface ProfileVisitUi {
  todayCount: number;
  latestVisitor: UserUi | null;
}

export interface VisitorRecordUi {
  id: string;
  username: string;
  screenName: string;
  avatarUrl: string;
  bio: string;
  recordedAt: number;
}

export interface UserUi {
  location?: string;
  verifiedText?: string;
  joined?: string;
  id: string;
  username: string;
  screenName: string;
  bio: string;
  followingCount: number;
  followerCount: number;
  postCount: number;
  verified: boolean;
  following: boolean;
  avatarUrl: string;
  visitInfo: ProfileVisitUi | null;
}

export interface TopicUi {
  picture?: string;
  subscribers?: string;
  id: string;
  content: string;
  briefIntro: string;
  followersCount: number;
  postsCount: number;
}

export interface Mention {
  original?: string;
  avatar?: string;
  name: string;
  username: string;
}

export interface CommentUi {
  mentions?: Mention[];
  linkTitle?: string;
  linkUrl?: string;
  id: string;
  createdMillis: number;
  imageUrls: string[];
  replies: CommentUi[];
  content: string;
  timeText: string;
  authorName: string;
  authorUsername: string;
  authorAvatar: string;
  likeCount: number;
  liked: boolean;
}

export interface NoticeUi {
  id: string;
  actionText: string;
  actorUsername: string;
  actorName: string;
  actorAvatar: string;
  text: string;
  timeText: string;
  isLike: boolean;
  isMention: boolean;
  kind: string;
  targetId: string;
  targetText: string;
  targetImageUrl: string;
}

export interface ApiStoryPicture {
  key?: string;
  thumbnailUrl?: string;
  smallPicUrl?: string;
  middlePicUrl?: string;
  picUrl?: string;
  width?: number;
  height?: number;
  format?: string;
}

export interface ApiStory {
  id?: string;
  type?: string;
  storyType?: string;
  user?: ApiUser | null;
  status?: string;
  picture?: ApiStoryPicture | null;
  liked?: boolean;
  likeCount?: number;
  commentCount?: number;
  viewerCount?: number;
  createdAt?: string;
  textLabels?: string[] | null;
}

export interface StoryUi {
  id: string;
  userId: string;
  username: string;
  authorName: string;
  avatarUrl: string;
  imageUrl: string;
  thumbUrl: string;
  createdAt: string;
  timeText: string;
  liked: boolean;
  likeCount: number;
  commentCount: number;
  viewerCount: number;
  text: string;
}

export interface StoryGroupUi {
  userId: string;
  username: string;
  authorName: string;
  avatarUrl: string;
  latestAt: string;
  latestTimeText: string;
  stories: StoryUi[];
  unread: boolean;
}

export interface UserListPage {
  users: UserUi[];
  loadMoreKey: Object | null;
}

export interface FeedPage {
  posts: ApiPost[];
  loadMoreKey: Object | null;
}

export interface CommentPage {
  comments: CommentUi[];
  loadMoreKey: Object | null;
}

export interface SearchResultUi {
  posts: PostUi[];
  users: UserUi[];
  topics: TopicUi[];
}

export interface LoginWaitResult {
  state: string; // confirmed / pending / expired / error
  message: string;
}

export interface RawResponse {
  status: number;
  text: string;
  headers: Record<string, string>;
}
