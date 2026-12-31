import { firstWebAddress, mentionText } from '../util/WebLinks';
import {
  ApiComment,
  ApiImage,
  ApiNotification,
  ApiPost,
  ApiStory,
  ApiStoryPicture,
  ApiTopic,
  ApiUser,
  CommentUi,
  Mention,
  ApiLinkInfo,
  ApiVideo,
  NoticeUi,
  ProfileVisitUi,
  PostUi,
  StoryGroupUi,
  StoryUi,
  TopicUi,
  UserUi
} from './Models';
import { formatRelativeTime } from '../util/TimeUtil';

function textOr(value: string | undefined | null, fallback: string = ''): string {
  if (typeof value !== 'string' || value === '') {
    return fallback;
  }
  return value;
}

function numberOr(value: number | undefined | null, fallback: number = 0): number {
  if (value === undefined || value === null) {
    return fallback;
  }
  return value;
}

export function pickImageUrl(image: ApiImage | undefined | null): string {
  if (image === undefined || image === null) {
    return '';
  }
  const pic: string = textOr(image.picUrl);
  if (pic !== '') {
    return pic;
  }
  const middle: string = textOr(image.middlePicUrl);
  if (middle !== '') {
    return middle;
  }
  return textOr(image.thumbnailUrl, textOr(image.smallPicUrl));
}

export function toUserUi(user: ApiUser | undefined | null): UserUi {
  if (user === undefined || user === null) {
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
  const uid: string = textOr(user.id);
  const username: string = textOr(user.username);
  let fallbackName: string = '即友';
  if (username !== '' && username !== uid && !/^[+0-9*]+$/.test(username) && !/^[0-9a-fA-F-]{16,}$/.test(username)) {
    fallbackName = username;
  }
  const screenName: string = textOr(user.screenName, textOr(user.nickname, fallbackName));
  let following: number = numberOr(user.followingCount);
  if (following === 0 && user.statsCount !== undefined && user.statsCount !== null) {
    following = numberOr(user.statsCount.followingCount);
  }
  let follower: number = numberOr(user.followerCount, numberOr(user.followersCount));
  if (follower === 0 && user.statsCount !== undefined && user.statsCount !== null) {
    follower = numberOr(user.statsCount.followedCount);
  }
  // -1 表示接口未提供总数，保留真实的 0。
  let posts: number = numberOr(user.postCount, -1);
  if (posts <= 0 && user.statsCount !== undefined && user.statsCount !== null) {
    posts = numberOr(user.statsCount.postCount, posts);
  }
  let avatarUrl: string = pickImageUrl(user.avatarImage);
  if (avatarUrl === '') {
    avatarUrl = textOr(user.profileImageUrl);
  }
  let visitInfo: ProfileVisitUi | null = null;
  const pv = user.profileVisitInfo;
  if (pv !== undefined && pv !== null) {
    let latest: UserUi | null = null;
    if (pv.latestVisitor !== undefined && pv.latestVisitor !== null) {
      latest = toUserUi(pv.latestVisitor);
    }
    visitInfo = {
      todayCount: numberOr(pv.todayCount),
      latestVisitor: latest
    };
  }
  return {
    id: uid,
    username: username,
    screenName: screenName,
    bio: textOr(user.bio, textOr(user.briefIntro)),
    location: textOr(user.city) || textOr(user.province) || textOr(user.country),
    verifiedText: textOr(user.verifyMessage),
    joined: /^\d{4}-\d\d-/.test(textOr(user.createdAt)) ? textOr(user.createdAt).slice(0, 7).replace('-', '.') : '',
    followingCount: following,
    followerCount: follower,
    postCount: posts,
    verified: user.verified === true || user.isVerified === true,
    following: user.following === true,
    avatarUrl: avatarUrl,
    visitInfo: visitInfo
  };
}

export function toTopicUi(topic: ApiTopic | undefined | null): TopicUi {
  if (topic === undefined || topic === null) {
    return {
      id: '',
      content: '',
      briefIntro: '',
      followersCount: 0,
      postsCount: 0
    };
  }
  return {
    id: textOr(topic.id),
    content: textOr(topic.content),
    briefIntro: textOr(topic.intro).trim() || textOr(topic.briefIntro).trim(),
    picture: webUrl(pickImageUrl(topic.squarePicture)) || webUrl(topic.pictureUrl),
    subscribers: textOr(topic.subscribersDescription),
    followersCount: numberOr(topic.subscribersCount, numberOr(topic.followersCount, -1)),
    postsCount: numberOr(topic.postsCount, -1)
  };
}

export function isPostLike(post: ApiPost): boolean {
  const id: string = textOr(post.id);
  if (id === '') {
    return false;
  }
  return post.type === 'ORIGINAL_POST' || post.type === 'REPOST';
}

function webUrl(value: string | undefined): string {
  if (typeof value !== 'string') { return ''; }
  const url = value.trim().replace(/^\/\//, 'https://');
  return /^https?:\/\/[^\s/?#@\\]+(?:[/?#][^\s]*)?$/i.test(url) ? url : '';
}
function linkAddress(info?: ApiLinkInfo | null): string {
  return webUrl(info?.linkUrl) || webUrl(info?.url) || webUrl(info?.originalUrl);
}

function linkCover(info?: ApiLinkInfo | null): string {
  return webUrl(info?.pictureUrl) || webUrl(pickImageUrl(info?.image)) || webUrl(info?.coverUrl) ||
    webUrl(info?.imageUrl) || webUrl(info?.thumbnailUrl);
}

function mediaAddresses(media: ApiVideo | undefined | null, direct: string, link: string): string[] {
  const urls: string[] = [];
  const extra: string[] = Array.isArray(media?.urls) ? (media?.urls ?? []) : [];
  const candidates = [media?.mp4Url, media?.playUrl, media?.videoUrl, media?.mediaUrl, direct,
    media?.url720p, media?.url480p, media?.highQualityUrl, media?.lowQualityUrl, media?.sourceUrl,
    media?.url, media?.hlsUrl, ...extra, /\.(mp4|m3u8|webm|m4v)(?:[?#]|$)/i.test(link) ? link : ''];
  for (const raw of candidates) {
    const address = webUrl(raw);
    if (address && !urls.includes(address)) { urls.push(address); }
  }
  return urls;
}

function inlineMentions(links?: ApiLinkInfo[] | null): Mention[] {
  const result: Mention[] = [];
  for (const link of links ?? []) {
    if (!link || textOr(link.type).toLowerCase() !== 'mention') { continue; }
    const original = textOr(link.originalUrl).trim();
    const path = textOr(link.url).split(/[?#]/)[0].replace(/\/+$/, '');
    let username = path.slice(path.lastIndexOf('/') + 1);
    try { username = decodeURIComponent(username); } catch (_) { continue; }
    if (!username || /[\s/?#\\]/.test(username)) { continue; }
    const title = textOr(link.title).trim().replace(/^@/, '');
    const name = title || (original.startsWith('@') ? original.slice(1) : username);
    result.push({ name: name, username: username, original: original, avatar: pickImageUrl(link.image) });
  }
  return result;
}

function firstLink(links?: ApiLinkInfo[] | null): ApiLinkInfo | undefined {
  return links?.find((v: ApiLinkInfo) => !!v && (!v.type || v.type.toLowerCase() === 'link') && !!linkAddress(v));
}

function postMentions(post?: ApiPost | null): Mention[] {
  const people = inlineMentions(post?.urlsInText);
  if (!post || !post.content || (!post.content.includes('@') && !people.length)) { return people; }
  for (const users of [post.mentionUsers, post.mentionedUsers, post.mentions, post.targetUsers, post.users]) {
    if (!Array.isArray(users)) { continue; }
    for (const person of users) {
      if (!person) { continue; }
      const username = textOr(person.username) || textOr(person.id);
      const name = textOr(person.screenName) || textOr(person.nickname) || username;
      if (!username || !name) { continue; }
      const avatar = pickImageUrl(person.avatarImage) || textOr(person.profileImageUrl);
      people.push({ name: name, username: username, avatar: avatar });
    }
  }
  return people;
}

export function toPostUi(post: ApiPost): PostUi {
  const type: string = textOr(post.type, 'ORIGINAL_POST');
  const content: string = textOr(post.content);
  const createdAt: string = textOr(post.createdAt, textOr(post.actionTime));

  let authorName: string = '';
  let authorUsername: string = '';
  let avatarUrl: string = '';
  if (post.user !== undefined && post.user !== null) {
    const uid: string = textOr(post.user.id);
    const uname: string = textOr(post.user.username);
    authorUsername = uname !== '' ? uname : uid;
    let fallbackName: string = '即友';
    if (uname !== '' && uname !== uid && !/^[+0-9*]+$/.test(uname) && !/^[0-9a-fA-F-]{16,}$/.test(uname)) {
      fallbackName = uname;
    }
    authorName = textOr(post.user.screenName, textOr(post.user.nickname, fallbackName));
    avatarUrl = pickImageUrl(post.user.avatarImage);
    if (avatarUrl === '') {
      avatarUrl = textOr(post.user.profileImageUrl);
    }
  }

  let topicId: string = '';
  let topicName: string = '';
  if (post.topic !== undefined && post.topic !== null) {
    topicId = textOr(post.topic.id);
    topicName = textOr(post.topic.content);
  }

  const imageUrls: string[] = [];
  const imageAspects: number[] = [];
  const thumbnailUrls: string[] = [];
  if (post.pictures !== undefined && post.pictures !== null) {
    for (const pic of post.pictures) {
      const url: string = pickImageUrl(pic);
      if (url !== '') {
        imageUrls.push(url);
        const small = webUrl(pic.smallPicUrl) || webUrl(pic.thumbnailUrl);
        const middle = webUrl(pic.middlePicUrl);
        thumbnailUrls.push(post.pictures.length > 2 ? (small || middle || url) : (middle || url));
        let aspect: number = 0;
        if (pic.width !== undefined && pic.height !== undefined && pic.width > 0 && pic.height > 0) {
          aspect = pic.width / pic.height;
        }
        imageAspects.push(aspect);
      }
    }
  }

  const original = toUserUi(post.target?.user);
  let targetAuthorName: string = '';
  let targetContent: string = '';
  const targetImageUrls: string[] = [];
  const targetThumbnailUrls: string[] = [];
  if (post.target !== undefined && post.target !== null) {
    const target: ApiPost = post.target;
    if (target.user !== undefined && target.user !== null) {
      targetAuthorName = textOr(target.user.screenName, textOr(target.user.nickname));
    }
    targetContent = textOr(target.content);
    if (target.pictures !== undefined && target.pictures !== null) {
      for (const pic of target.pictures) {
        const url: string = pickImageUrl(pic);
        if (url !== '') {
          targetImageUrls.push(url);
          targetThumbnailUrls.push(webUrl(pic.smallPicUrl) || webUrl(pic.thumbnailUrl) || webUrl(pic.middlePicUrl) || url);
        }
      }
    }
  }

  let pinned: boolean = false;
  if (post.pinned !== undefined && post.pinned !== null && post.pinned.personalUpdate === true) {
    pinned = true;
  }

  const mentions = postMentions(post);
  const targetMentions = postMentions(post.target);
  const targetLink = post.target?.linkInfo ?? firstLink(post.target?.urlsInText);
  const targetLinkUrl = linkAddress(targetLink) || firstWebAddress(mentionText(targetContent, targetMentions));
  const link = post.linkInfo ?? firstLink(post.urlsInText) ?? targetLink;
  const media = post.video ?? post.target?.video;
  const linkTitle = textOr(link?.title).trim();
  const linkUrl = linkAddress(link) || firstWebAddress(mentionText(content, mentions));
  const host = (linkUrl.split('/')[2] ?? '').split(/[?#]/)[0];
  const sources = mediaAddresses(media, textOr(post.videoUrl) || textOr(post.target?.videoUrl), linkUrl);
  const videoUrl = sources[0] || '';

  return {
    id: textOr(post.id),
    type: type,
    content: content,
    createdAt: createdAt,
    timeText: formatRelativeTime(createdAt),
    authorName: authorName,
    authorUsername: authorUsername,
    avatarUrl: avatarUrl,
    topicId: topicId,
    topicName: topicName,
    likeCount: numberOr(post.likeCount),
    commentCount: numberOr(post.commentCount),
    repostCount: numberOr(post.repostCount, numberOr(post.shareCount)),
    liked: post.liked === true,
    pinned: pinned,
    imageUrls: imageUrls,
    thumbnailUrls: thumbnailUrls,
    imageAspects: imageAspects,
    linkImage: linkCover(link),
    videoSources: sources,
    linkSource: textOr(link?.source) || host,
    linkDescription: textOr(link?.description) || textOr(link?.summary),
    videoUrl: videoUrl,
    linkTitle: linkTitle,
    linkUrl: linkUrl,
    hasVideo: !!media || !!videoUrl,
    videoCover: pickImageUrl(media?.image) || webUrl(media?.coverUrl) || (videoUrl ? webUrl(link?.pictureUrl) : ''),
    targetId: textOr(post.target?.id),
    targetAuthorName: targetAuthorName || (post.target?.user ? original.screenName : ''),
    targetAuthorUsername: original.username || original.id,
    mentions: mentions,
    targetMentions: targetMentions,
    targetTopicId: textOr(post.target?.topic?.id),
    targetTopicName: textOr(post.target?.topic?.content),
    targetAvatarUrl: original.avatarUrl,
    targetLikeCount: post.target?.likeCount,
    targetCommentCount: post.target?.commentCount,
    targetRepostCount: post.target?.repostCount ?? post.target?.shareCount,
    targetLinkImage: linkCover(targetLink),
    targetLinkSource: textOr(targetLink?.source),
    targetLinkUrl: targetLinkUrl,
    targetLinkTitle: textOr(targetLink?.title).trim(),
    targetContent: targetContent,
    targetThumbnailUrls: targetThumbnailUrls,
    targetImageUrls: targetImageUrls
  };
}

export function toCommentUi(comment: ApiComment, nested: boolean = false): CommentUi {
  let authorName: string = '即友';
  let authorUsername: string = '';
  let authorAvatar: string = '';
  if (comment.user !== undefined && comment.user !== null) {
    const uid: string = textOr(comment.user.id);
    const uname: string = textOr(comment.user.username);
    authorUsername = uname !== '' ? uname : uid;
    let fallbackName: string = '即友';
    if (uname !== '' && uname !== uid && !/^[+0-9*]+$/.test(uname) && !/^[0-9a-fA-F-]{16,}$/.test(uname)) {
      fallbackName = uname;
    }
    authorName = textOr(comment.user.screenName, textOr(comment.user.nickname, fallbackName));
    authorAvatar = pickImageUrl(comment.user.avatarImage);
    if (authorAvatar === '') {
      authorAvatar = textOr(comment.user.profileImageUrl);
    }
  }
  const images: string[] = [];
  for (const picture of comment.pictures ?? []) {
    const url = pickImageUrl(picture);
    if (url !== '') { images.push(url); }
  }
  const replies: CommentUi[] = [];
  if (!nested) {
    for (const reply of comment.replies ?? []) {
      if (reply && reply.id) { replies.push(toCommentUi(reply, true)); }
    }
  }
  const mentions = inlineMentions(comment.urlsInText);
  const link = firstLink(comment.urlsInText);
  for (const person of comment.mentionUsers ?? comment.mentionedUsers ?? comment.targetUsers ?? []) {
    if (!person) { continue; }
    const username = textOr(person.username) || textOr(person.id);
    const name = textOr(person.screenName) || textOr(person.nickname) || username;
    if (username && name) {
      mentions.push({ name: name, username: username,
        avatar: pickImageUrl(person.avatarImage) || textOr(person.profileImageUrl) });
    }
  }
  const millis = Date.parse(textOr(comment.createdAt));
  return {
    id: textOr(comment.id),
    mentions: mentions,
    linkTitle: textOr(link?.title),
    linkUrl: linkAddress(link),
    createdMillis: Number.isFinite(millis) ? millis : 0,
    imageUrls: images,
    replies: replies,
    content: textOr(comment.content),
    timeText: formatRelativeTime(textOr(comment.createdAt)),
    authorName: authorName,
    authorUsername: authorUsername,
    authorAvatar: authorAvatar,
    likeCount: numberOr(comment.likeCount),
    liked: comment.liked === true
  };
}

export function toNoticeUi(notice: ApiNotification): NoticeUi {
  const action = notice.actionItem !== undefined && notice.actionItem !== null ? notice.actionItem : null;
  let actorName: string = '';
  let actorUsername: string = '';
  let actorAvatar: string = '';
  // 真实接口把触发用户放在 actionItem.users 里（如点赞/评论/关注/打招呼）
  if (action !== null && action.users !== undefined && action.users !== null && action.users.length > 0) {
    const actor: ApiUser = action.users[0];
    actorUsername = textOr(actor.username) || textOr(actor.id);
    actorName = textOr(actor.screenName, textOr(actor.nickname));
    actorAvatar = pickImageUrl(actor.avatarImage);
    if (actorAvatar === '') {
      actorAvatar = textOr(actor.profileImageUrl);
    }
    if (actorName !== '' && action.usersCount !== undefined && action.usersCount !== null && action.usersCount > 1) {
      actorName = actorName + ' 等 ' + action.usersCount + ' 人';
    }
  }
  // 兼容旧结构：user / actors / users
  if (actorName === '' && notice.user !== undefined && notice.user !== null) {
    actorUsername = textOr(notice.user.username) || textOr(notice.user.id);
    actorName = textOr(notice.user.screenName, textOr(notice.user.nickname));
    actorAvatar = pickImageUrl(notice.user.avatarImage);
    if (actorAvatar === '') {
      actorAvatar = textOr(notice.user.profileImageUrl);
    }
  }
  if (actorName === '' && notice.actors !== undefined && notice.actors !== null && notice.actors.length > 0) {
    const actor2: ApiUser = notice.actors[0];
    actorUsername = textOr(actor2.username) || textOr(actor2.id);
    actorName = textOr(actor2.screenName, textOr(actor2.nickname));
    actorAvatar = pickImageUrl(actor2.avatarImage);
    if (actorAvatar === '') {
      actorAvatar = textOr(actor2.profileImageUrl);
    }
  }
  if (actorName === '' && notice.users !== undefined && notice.users !== null && notice.users.length > 0) {
    const actor3: ApiUser = notice.users[0];
    actorUsername = textOr(actor3.username) || textOr(actor3.id);
    actorName = textOr(actor3.screenName, textOr(actor3.nickname));
    actorAvatar = pickImageUrl(actor3.avatarImage);
    if (actorAvatar === '') {
      actorAvatar = textOr(actor3.profileImageUrl);
    }
  }

  let targetId: string = '';
  let targetText: string = '';
  let targetImageUrl: string = '';
  if (notice.referenceItem !== undefined && notice.referenceItem !== null) {
    const ref = notice.referenceItem;
    targetId = textOr(ref.id);
    targetText = textOr(ref.content);
    targetImageUrl = textOr(ref.referenceImageUrl);
  }
  if (targetId === '' && notice.target) {
    targetId = textOr(notice.target.id);
    targetText = textOr(notice.target.content);
  }
  if (targetId === '' && action?.targetType === 'ORIGINAL_POST') {
    targetId = textOr(action.targetId);
  }

  const rawType: string = textOr(notice.type);
  const actionType: string = action !== null ? textOr(action.type) : '';
  let actionText: string = '有新消息';
  if (rawType.indexOf('CURIOSITY_MENTION_ME_ANSWER') >= 0) {
    actionText = '在问题下提到了你';
  } else if (rawType.indexOf('AVATAR_GREET') >= 0 || actionType === 'AVATAR_GREET') {
    actionText = '和你打了招呼';
  } else if (rawType.indexOf('FOLLOW') >= 0 || actionType === 'FOLLOW') {
    actionText = '关注了你';
  } else if (rawType.indexOf('LIKE') >= 0 || actionType === 'LIKE') {
    actionText = rawType.indexOf('COMMENT') >= 0 ? '赞了你的评论' : '赞了你的动态';
  } else if (rawType.indexOf('REPLY') >= 0) {
    actionText = '回复了你';
  } else if (rawType.indexOf('COMMENT') >= 0 || actionType === 'COMMENT') {
    actionText = '评论了你的动态';
  } else if (rawType.indexOf('MENTION') >= 0) {
    actionText = '提到了你';
  } else if (rawType.indexOf('REPOST') >= 0) {
    actionText = '转发了你的动态';
  } else if (rawType.indexOf('POKE') >= 0) {
    actionText = '拍了拍你';
  }

  let text: string = textOr(notice.content, textOr(notice.text));
  if (text === '' && action !== null) {
    text = textOr(action.content);
  }
  if (text === '' && notice.target !== undefined && notice.target !== null) {
    text = textOr(notice.target.content);
  }

  const likeNotice: boolean = rawType.indexOf('LIKE') >= 0 || actionType.indexOf('LIKE') >= 0 || actionText.indexOf('赞') >= 0;
  const followNotice: boolean = rawType.indexOf('FOLLOW') >= 0 || actionType.indexOf('FOLLOW') >= 0 || actionText.indexOf('关注') >= 0;
  const commentNotice: boolean = rawType.indexOf('COMMENT') >= 0 || rawType.indexOf('REPLY') >= 0 ||
    rawType.indexOf('REPOST') >= 0 || actionType.indexOf('COMMENT') >= 0 || actionType.indexOf('REPLY') >= 0 ||
    actionText.indexOf('评论') >= 0 || actionText.indexOf('回复') >= 0 || actionText.indexOf('转发') >= 0;
  const mentionNoticeOnly: boolean = rawType.indexOf('MENTION') >= 0 || actionType.indexOf('MENTION') >= 0 || actionText.indexOf('提到') >= 0;
  let kind: string = 'other';
  if (followNotice) {
    kind = 'follow';
  } else if (likeNotice) {
    kind = 'like';
  } else if (commentNotice) {
    kind = 'comment';
  } else if (mentionNoticeOnly) {
    kind = 'mention';
  }
  const mentionNotice: boolean = !likeNotice && (
    rawType.indexOf('MENTION') >= 0 || rawType.indexOf('COMMENT') >= 0 || rawType.indexOf('REPLY') >= 0 ||
    actionType.indexOf('MENTION') >= 0 || actionType.indexOf('COMMENT') >= 0 || actionType.indexOf('REPLY') >= 0 ||
    actionText.indexOf('评论') >= 0 || actionText.indexOf('回复') >= 0 || actionText.indexOf('提到') >= 0
  );
  let noticeTime: string = formatRelativeTime(textOr(notice.createdAt));
  if (noticeTime.indexOf('年') >= 0) {
    noticeTime = noticeTime.replace('年', '-').replace('月', '-').replace('日', '');
  }
  return {
    id: textOr(notice.id),
    actionText: actionText,
    actorUsername: actorUsername,
    actorName: actorName,
    actorAvatar: actorAvatar,
    text: text,
    timeText: noticeTime,
    isLike: likeNotice,
    isMention: mentionNotice,
    kind: kind,
    targetId: targetId,
    targetText: targetText,
    targetImageUrl: targetImageUrl
  };
}

function pickStoryImageUrl(picture: ApiStoryPicture | undefined | null): string {
  if (picture === undefined || picture === null) {
    return '';
  }
  const pic: string = textOr(picture.picUrl);
  if (pic !== '') {
    return pic;
  }
  const middle: string = textOr(picture.middlePicUrl);
  if (middle !== '') {
    return middle;
  }
  const small: string = textOr(picture.smallPicUrl);
  if (small !== '') {
    return small;
  }
  return textOr(picture.thumbnailUrl);
}

function storyTextOf(story: ApiStory): string {
  const labels: string[] | null | undefined = story.textLabels;
  if (labels === undefined || labels === null) {
    return '';
  }
  for (const label of labels) {
    if (label !== undefined && label !== null && label !== '') {
      return label;
    }
  }
  return '';
}

export function toStoryUi(story: ApiStory): StoryUi {
  const user: UserUi = toUserUi(story.user);
  const imageUrl: string = pickStoryImageUrl(story.picture);
  let thumbUrl: string = '';
  if (story.picture !== undefined && story.picture !== null) {
    thumbUrl = textOr(story.picture.thumbnailUrl);
    if (thumbUrl === '') {
      thumbUrl = textOr(story.picture.smallPicUrl);
    }
  }
  if (thumbUrl === '') {
    thumbUrl = imageUrl;
  }
  const createdAt: string = textOr(story.createdAt);
  return {
    id: textOr(story.id),
    userId: user.id !== '' ? user.id : user.username,
    username: user.username,
    authorName: user.screenName,
    avatarUrl: user.avatarUrl,
    imageUrl: imageUrl !== '' ? imageUrl : thumbUrl,
    thumbUrl: thumbUrl,
    createdAt: createdAt,
    timeText: createdAt === '' ? '' : formatRelativeTime(createdAt),
    liked: story.liked === true,
    likeCount: numberOr(story.likeCount),
    commentCount: numberOr(story.commentCount),
    viewerCount: numberOr(story.viewerCount),
    text: storyTextOf(story)
  };
}

export function toStoryGroupUi(user: ApiUser, stories: StoryUi[]): StoryGroupUi {
  const u: UserUi = toUserUi(user);
  const sorted: StoryUi[] = [];
  for (const s of stories) {
    sorted.push(s);
  }
  sorted.sort((a: StoryUi, b: StoryUi): number => {
    const ta: number = Date.parse(a.createdAt);
    const tb: number = Date.parse(b.createdAt);
    if (!isNaN(ta) && !isNaN(tb) && ta !== tb) {
      return tb - ta;
    }
    if (a.createdAt === b.createdAt) {
      return 0;
    }
    return a.createdAt < b.createdAt ? 1 : -1;
  });
  let latestAt: string = '';
  let latestTimeText: string = '';
  if (sorted.length > 0) {
    latestAt = sorted[0].createdAt;
    latestTimeText = sorted[0].timeText;
  }
  const status: string = textOr(user.storyStatus).toUpperCase();
  return {
    userId: u.id !== '' ? u.id : u.username,
    username: u.username,
    authorName: u.screenName === '' ? '即友' : u.screenName,
    avatarUrl: u.avatarUrl,
    latestAt: latestAt,
    latestTimeText: latestTimeText,
    stories: sorted,
    unread: status !== '' && status !== 'READ'
  };
}
