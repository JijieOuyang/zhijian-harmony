import { WebLink, mediaSite, pageCard, isWebAddress } from '../util/WebLinks';
import { http } from '@kit.NetworkKit';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import {
  ApiComment,
  ApiNotification,
  ApiPost,
  ApiStory,
  ApiTopic,
  ApiUser,
  CommentPage,
  CommentUi,
  FeedPage,
  LoginWaitResult,
  NoticeUi,
  PostUi,
  RawResponse,
  SearchResultUi,
  StoryGroupUi,
  StoryUi,
  TopicUi,
  UserListPage,
  UserUi
} from '../model/Models';
import {
  isPostLike,
  toCommentUi,
  toNoticeUi,
  toPostUi,
  toStoryGroupUi,
  toStoryUi,
  toTopicUi,
  toUserUi
} from '../model/Normalize';

const BASE_URL: string = 'https://api.ruguoapp.com';
const SMS_PATH: string = '/api/graphql';
const SMS_ORIGIN: string = 'https://web-api.okjike.com';
const WEB_ORIGIN: string = 'https://web.okjike.com';
const WEB_UA: string = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';
const PREF_NAME: string = 'jike_harmony_prefs';
const EMPTY_BODY: Record<string, Object> = {};

export interface NoticePage {
  items: NoticeUi[];
  loadMoreKey: Object | null;
}

/**
 * 即刻 Web API 客户端（逆向接口，仅供学习研究使用）。
 * 登录方式：扫码登录（sessions.create → 展示二维码 → sessions.wait_for_confirmation 轮询）。
 * 令牌保存在本地 preferences 中，401 时自动用 refresh token 续期并重试一次。
 */
export class JikeApi {
  private static instance: JikeApi | null = null;
  private prefs: preferences.Preferences | null = null;
  private accessToken: string = '';
  private refreshToken: string = '';
  private refreshPromise: Promise<boolean> | null = null;
  private sessionGen: number = 0;

  static get(): JikeApi {
    if (JikeApi.instance === null) {
      JikeApi.instance = new JikeApi();
    }
    return JikeApi.instance;
  }

  async init(context: common.UIAbilityContext): Promise<void> {
    if (this.prefs !== null) {
      return;
    }
    try {
      this.prefs = await preferences.getPreferences(context, PREF_NAME);
    } catch (err) {
      this.prefs = null;
    }
    this.accessToken = await this.readPref('accessToken');
    this.refreshToken = await this.readPref('refreshToken');
  }

  hasToken(): boolean {
    return this.accessToken !== '';
  }

  async logout(): Promise<void> {
    this.sessionGen = this.sessionGen + 1;
    this.refreshPromise = null;
    this.accessToken = '';
    this.refreshToken = '';
    if (this.prefs !== null) {
      try {
        await this.prefs.put('accessToken', '');
        await this.prefs.put('refreshToken', '');
        await this.prefs.flush();
      } catch (err) {
        // 忽略清理本地登录态失败
      }
    }
  }

  private async readPref(key: string): Promise<string> {
    if (this.prefs === null) {
      return '';
    }
    try {
      const value: preferences.ValueType = await this.prefs.get(key, '');
      if (typeof value === 'string') {
        return value;
      }
    } catch (err) {
      // 读取失败按空串处理
    }
    return '';
  }

  private async saveTokens(access: string, refresh: string): Promise<void> {
    this.accessToken = access;
    if (refresh !== '') {
      this.refreshToken = refresh;
    }
    if (this.prefs !== null) {
      try {
        await this.prefs.put('accessToken', this.accessToken);
        await this.prefs.put('refreshToken', this.refreshToken);
        await this.prefs.flush();
      } catch (err) {
        // 忽略保存 token 失败
      }
    }
  }

  /* -------------------------- 底层 HTTP -------------------------- */

  private toHeaderMap(header: Object): Record<string, string> {
    const map: Record<string, string> = {};
    const rec: Record<string, Object> = header as Record<string, Object>;
    const keys: string[] = Object.keys(rec);
    for (const key of keys) {
      map[key.toLowerCase()] = String(rec[key]);
    }
    return map;
  }

  private async send(method: http.RequestMethod, path: string, body: Object | null, auth: boolean,
    extra: Record<string, string> | null): Promise<RawResponse> {
    const request: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Origin': WEB_ORIGIN,
        'Referer': WEB_ORIGIN + '/',
        'User-Agent': WEB_UA,
        'Accept': 'application/json, text/plain, */*',
        'Accept-Language': 'zh-CN,zh;q=0.9',
        'Content-Type': 'application/json'
      };
      if (auth && this.accessToken !== '') {
        headers['x-jike-access-token'] = this.accessToken;
      }
      if (extra !== null) {
        const extraKeys: string[] = Object.keys(extra);
        for (const k of extraKeys) {
          headers[k] = extra[k];
        }
      }
      const options: http.HttpRequestOptions = {
        method: method,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 20000
      };
      if (body !== null) {
        options.extraData = JSON.stringify(body);
      }
      const sms = path === SMS_PATH;
      if (sms && auth) { throw new Error('短信请求不能带入已有登录态'); }
      const response: http.HttpResponse = await request.request((sms ? SMS_ORIGIN : BASE_URL) + path, options);
      const responseHeaders = this.toHeaderMap(response.header);
      if (sms && response.cookies) {
        responseHeaders['set-cookie'] = (responseHeaders['set-cookie'] || '') + ';' + response.cookies;
      }
      let text: string = '';
      if (typeof response.result === 'string') {
        text = response.result;
      }
      const status: number = Number(response.responseCode);
      return {
        status: status,
        text: text,
        headers: responseHeaders
      };
    } catch (err) {
      const error: Error = err as Error;
      throw new Error('网络请求失败：' + (error.message !== undefined ? error.message : '未知错误'));
    } finally {
      request.destroy();
    }
  }

  private parseObject(text: string): Object {
    try {
      return JSON.parse(text) as Object;
    } catch (err) {
      const empty: Record<string, Object> = {};
      return empty;
    }
  }

  private errorMessage(response: RawResponse): string {
    const root: Object = this.parseObject(response.text);
    if (!root) { return 'HTTP ' + response.status; }
    const rec: Record<string, Object> = root as Record<string, Object>;
    const keys: string[] = ['error', 'message', 'toast', 'errorMessage'];
    for (const key of keys) {
      const value: Object = rec[key];
      if (typeof value === 'string' && (value as string).trim() !== '') {
        return value as string;
      }
    }
    const data: Object = rec['data'];
    if (data !== undefined && data !== null && !Array.isArray(data)) {
      const dataRec: Record<string, Object> = data as Record<string, Object>;
      const keys2: string[] = ['error', 'message'];
      for (const key of keys2) {
        const value2: Object = dataRec[key];
        if (typeof value2 === 'string' && (value2 as string).trim() !== '') {
          return value2 as string;
        }
      }
    }
    return 'HTTP ' + response.status;
  }

  private ensureOk(response: RawResponse): void {
    if (response.status < 200 || response.status >= 300) {
      throw new Error(this.errorMessage(response));
    }
    const root: Object = this.parseObject(response.text);
    const rec: Record<string, Object> = root as Record<string, Object>;
    if (rec['success'] === false) {
      throw new Error(this.errorMessage(response));
    }
  }

  private async authed(method: http.RequestMethod, path: string, body: Object | null): Promise<RawResponse> {
    let response: RawResponse = await this.send(method, path, body, true, null);
    if (response.status === 401) {
      if (this.refreshToken !== '') {
        const ok: boolean = await this.refreshOnce();
        if (ok) {
          response = await this.send(method, path, body, true, null);
        }
      }
      if (response.status === 401) {
        throw new Error('登录已失效，请到「我 → 设置」退出登录后重新登录');
      }
    }
    return response;
  }

  // 多个请求同时 401 时只发起一次 refresh，避免 refresh token 轮换导致并发续期互相覆盖
  private async refreshOnce(): Promise<boolean> {
    if (this.refreshPromise !== null) {
      return this.refreshPromise;
    }
    const p: Promise<boolean> = this.refresh().then((ok: boolean) => {
      this.refreshPromise = null;
      return ok;
    }).catch(() => {
      this.refreshPromise = null;
      return false;
    });
    this.refreshPromise = p;
    return p;
  }

  private async refresh(): Promise<boolean> {
    const gen: number = this.sessionGen;
    const extra: Record<string, string> = {
      'x-jike-refresh-token': this.refreshToken,
      'x-jike-access-token': ''
    };
    const response: RawResponse = await this.send(http.RequestMethod.POST, '/app_auth_tokens.refresh', EMPTY_BODY, false, extra);
    if (gen !== this.sessionGen) {
      return false;
    }
    if (response.status < 200 || response.status >= 300) {
      return false;
    }
    let access: string = response.headers['x-jike-access-token'];
    let refresh: string = response.headers['x-jike-refresh-token'];
    if (access === undefined || access === '') {
      const root: Object = this.parseObject(response.text);
      access = this.readTokenFromBody(root, 'x-jike-access-token');
      if (access === '') {
        access = this.readTokenFromBody(root, 'accessToken');
      }
      refresh = this.readTokenFromBody(root, 'x-jike-refresh-token');
      if (refresh === '') {
        refresh = this.readTokenFromBody(root, 'refreshToken');
      }
    }
    if (access === undefined || access === '') {
      return false;
    }
    await this.saveTokens(access, refresh !== undefined ? refresh : '');
    return true;
  }

  private readTokenFromBody(root: Object, name: string): string {
    const rec: Record<string, Object> = root as Record<string, Object>;
    let value: Object = rec[name];
    if (value === undefined || value === null) {
      const data: Object = rec['data'];
      if (data !== undefined && data !== null && !Array.isArray(data)) {
        const dataRec: Record<string, Object> = data as Record<string, Object>;
        value = dataRec[name];
        if (value === undefined || value === null) {
          const data2: Object = dataRec['data'];
          if (data2 !== undefined && data2 !== null && !Array.isArray(data2)) {
            value = (data2 as Record<string, Object>)[name];
          }
        }
      }
    }
    if (typeof value === 'string') {
      return value as string;
    }
    return '';
  }

  private extractObjectList(root: Object): Object[] {
    if (Array.isArray(root)) {
      return root as Object[];
    }
    const rec: Record<string, Object> = root as Record<string, Object>;
    const data: Object = rec['data'];
    if (data !== undefined && data !== null) {
      if (Array.isArray(data)) {
        return data as Object[];
      }
      const dataRec: Record<string, Object> = data as Record<string, Object>;
      const inside: Object = dataRec['data'];
      if (inside !== undefined && inside !== null && Array.isArray(inside)) {
        return inside as Object[];
      }
    }
    return [];
  }

  private extractLoadMoreKey(root: Object): Object | null {
    const rec: Record<string, Object> = root as Record<string, Object>;
    const key: Object = rec['loadMoreKey'];
    if (key !== undefined && key !== null) {
      return key;
    }
    const data: Object = rec['data'];
    if (data !== undefined && data !== null && !Array.isArray(data)) {
      const dataRec: Record<string, Object> = data as Record<string, Object>;
      const key2: Object = dataRec['loadMoreKey'];
      if (key2 !== undefined && key2 !== null) {
        return key2;
      }
    }
    return null;
  }

  private extractUser(root: Object): ApiUser | null {
    const rec: Record<string, Object> = root as Record<string, Object>;
    const direct: Object = rec['user'];
    if (direct !== undefined && direct !== null && typeof direct === 'object' && !Array.isArray(direct)) {
      return direct as ApiUser;
    }
    const data: Object = rec['data'];
    if (data !== undefined && data !== null) {
      if (Array.isArray(data)) {
        const list: Object[] = data as Object[];
        if (list.length > 0 && typeof list[0] === 'object' && list[0] !== null) {
          return this.extractUser(list[0] as Object);
        }
      } else {
        const dataRec: Record<string, Object> = data as Record<string, Object>;
        const nested: Object = dataRec['user'];
        if (nested !== undefined && nested !== null && typeof nested === 'object' && !Array.isArray(nested)) {
          return nested as ApiUser;
        }
        if (dataRec['username'] !== undefined || dataRec['screenName'] !== undefined || dataRec['id'] !== undefined) {
          return dataRec as ApiUser;
        }
      }
    }
    if (rec['username'] !== undefined || rec['screenName'] !== undefined) {
      return rec as ApiUser;
    }
    return null;
  }

  private extractPost(root: Object): ApiPost | null {
    const rec: Record<string, Object> = root as Record<string, Object>;
    const data: Object = rec['data'];
    if (data !== undefined && data !== null && !Array.isArray(data)) {
      const dataRec: Record<string, Object> = data as Record<string, Object>;
      if (dataRec['id'] !== undefined) {
        return dataRec as ApiPost;
      }
    }
    if (rec['id'] !== undefined) {
      return rec as ApiPost;
    }
    return null;
  }

  /* -------------------------- 登录 -------------------------- */

  async createLoginSession(): Promise<string> {
    const response: RawResponse = await this.send(http.RequestMethod.POST, '/sessions.create', EMPTY_BODY, false, null);
    this.ensureOk(response);
    const root: Record<string, Object> = this.parseObject(response.text) as Record<string, Object>;
    const uuid: Object = root['uuid'];
    if (typeof uuid !== 'string' || (uuid as string) === '') {
      throw new Error('登录会话返回异常');
    }
    return uuid as string;
  }

  /* -------------------------- 手机号验证码登录 -------------------------- */

  // 短信请求只提交一次。服务端即使返回 200 也可能要求补充验证或拒绝请求。
  private smsResult(response: RawResponse, field: string): Record<string, Object> {
    const root = this.parseObject(response.text) as Record<string, Object>;
    const errors = root && root['errors'];
    const first = Array.isArray(errors) && errors.length ? errors[0] as Record<string, Object> : null;
    const reason = first && first['message'] ? String(first['message']) : this.errorMessage(response);
    if (response.status === 429 || /频繁|上限|次数过多|rate.limit|too many/i.test(reason)) {
      throw new Error('请求次数过多，请稍后再试或改用扫码登录');
    }
    if (response.status === 403 || /captcha|安全验证|图形验证|人机验证|风控/i.test(reason)) {
      throw new Error('服务端要求额外验证，请使用官方客户端完成验证或改用扫码登录');
    }
    const data = root && root['data'] as Record<string, Object>;
    const payload = data && data[field] as Record<string, Object>;
    if (response.status !== 200 || first || !payload || typeof payload !== 'object' || root['success'] === false) {
      if (response.status >= 500) { throw new Error('短信服务暂时不可用，请稍后重试'); }
      if (reason && /[\u4e00-\u9fa5]/.test(reason) && reason.length <= 100 && !/[0-9]{4}|https?:|token/i.test(reason)) {
        throw new Error(reason);
      }
      throw new Error('短信服务未确认请求（' + response.status + '），请稍后再试或改用扫码登录');
    }
    return payload;
  }

  async sendSmsCode(areaCode: string, mobile: string): Promise<void> {
    const variables: Record<string, string> = { 'areaCode': areaCode, 'mobilePhoneNumber': mobile };
    const body: Record<string, Object> = {
      'operationName': 'GetSmsCode',
      'variables': variables,
      'query': 'mutation GetSmsCode($areaCode:String!,$mobilePhoneNumber:String!){' +
        'getSmsCode(areaCode:$areaCode,mobilePhoneNumber:$mobilePhoneNumber,action:PHONE_MIX_LOGIN){action}}'
    };
    const response = await this.send(http.RequestMethod.POST, SMS_PATH, body, false, null);
    const result = this.smsResult(response, 'getSmsCode');
    if (result['action'] !== 'PHONE_MIX_LOGIN') {
      throw new Error('未收到发送确认，请稍后再试或改用扫码登录');
    }
  }

  private smsToken(response: RawResponse, payload: Object, name: string, alias: string): string {
    const header = response.headers[name];
    if (header) { return header; }
    const cookies = response.headers['set-cookie'] || '';
    for (const part of cookies.split(/[,;\r\n\t]/)) {
      const pair = part.trim();
      if (pair.startsWith(name + '=')) {
        const value = pair.substring(name.length + 1);
        if (value) { return value; }
      }
    }
    return this.readTokenFromBody(payload, name) || this.readTokenFromBody(payload, alias);
  }

  async loginWithSmsCode(areaCode: string, mobile: string, smsCode: string): Promise<void> {
    const variables: Record<string, string> = {
      'areaCode': areaCode, 'mobilePhoneNumber': mobile, 'smsCode': smsCode
    };
    const body: Record<string, Object> = {
      'operationName': 'MixLoginWithPhone',
      'variables': variables,
      'query': 'mutation MixLoginWithPhone($areaCode:String!,$mobilePhoneNumber:String!,$smsCode:String!){' +
        'mixLoginWithPhone(areaCode:$areaCode,mobilePhoneNumber:$mobilePhoneNumber,smsCode:$smsCode){isRegister}}'
    };
    const response = await this.send(http.RequestMethod.POST, SMS_PATH, body, false, null);
    const result = this.smsResult(response, 'mixLoginWithPhone');
    const access = this.smsToken(response, result, 'x-jike-access-token', 'accessToken');
    const refresh = this.smsToken(response, result, 'x-jike-refresh-token', 'refreshToken');
    if (!access) { throw new Error('未获得登录凭证，请改用扫码登录'); }
    await this.saveTokens(access, refresh);
  }
  async awaitLogin(uuid: string, isCurrent: () => boolean): Promise<LoginWaitResult> {
    const path: string = '/sessions.wait_for_confirmation?uuid=' + encodeURIComponent(uuid);
    const response: RawResponse = await this.send(http.RequestMethod.GET, path, null, false, null);
    if (response.status === 200) {
      let access: string = response.headers['x-jike-access-token'];
      let refresh: string = response.headers['x-jike-refresh-token'];
      if (access === undefined || access === '') {
        const root: Object = this.parseObject(response.text);
        access = this.readTokenFromBody(root, 'x-jike-access-token');
        if (access === '') {
          access = this.readTokenFromBody(root, 'accessToken');
        }
        refresh = this.readTokenFromBody(root, 'x-jike-refresh-token');
        if (refresh === '') {
          refresh = this.readTokenFromBody(root, 'refreshToken');
        }
      }
      if (access === undefined || access === '') {
        return { state: 'error', message: '确认成功但未取到访问令牌' };
      }
      if (!isCurrent()) { return { state: 'expired', message: '本次扫码已取消' }; }
      await this.saveTokens(access, refresh !== undefined ? refresh : '');
      return { state: 'confirmed', message: '登录成功' };
    }
    if (response.status === 400) {
      return { state: 'pending', message: '等待扫码确认' };
    }
    if (response.status === 404 || response.status === 410) {
      return { state: 'expired', message: '二维码已过期，请重新生成' };
    }
    return { state: 'error', message: this.errorMessage(response) };
  }

  /* -------------------------- 用户 -------------------------- */

  async getProfile(username: string = ''): Promise<UserUi> {
    // 与官方 Web 端一致：始终携带 username 参数（空串表示当前登录用户），否则部分字段可能不返回
    const path: string = '/1.0/users/profile?username=' + encodeURIComponent(username);
    const response: RawResponse = await this.authed(http.RequestMethod.GET, path, null);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const user: ApiUser | null = this.extractUser(root);
    if (user === null) {
      throw new Error('获取用户资料失败');
    }
    return toUserUi(user);
  }

  /* -------------------------- 用户关系 -------------------------- */

  // 仅提交用户主动修改的账号字段，传入空简介表示清空。写入后重新获取当前账号资料。
  async editProfile(name: string | undefined, bio: string | undefined): Promise<void> {
    const body: Record<string, Object> = {};
    if (name !== undefined) { body['screenName'] = name; }
    if (bio !== undefined) { body['bio'] = bio; }
    if (name === undefined && bio === undefined) { return; }
    const response = await this.authed(http.RequestMethod.POST, '/1.0/users/editProfile', body);
    this.ensureOk(response);
  }

  async searchMentionUsers(name: string): Promise<UserUi[]> {
    const body: Record<string, Object> = { 'keywords': name };
    const result = await this.authed(http.RequestMethod.POST, '/1.0/mentions/searchUser', body);
    this.ensureOk(result);
    return this.extractObjectList(this.parseObject(result.text)).map((raw: Object) => toUserUi(raw as ApiUser));
  }

  async getUserFollowingList(username: string, limit: number = 20, loadMoreKey: Object | null = null): Promise<UserListPage> {
    return this.getUserRelationList('/1.0/userRelation/getFollowingList', username, limit, loadMoreKey);
  }

  async getUserFollowerList(username: string, limit: number = 20, loadMoreKey: Object | null = null): Promise<UserListPage> {
    return this.getUserRelationList('/1.0/userRelation/getFollowerList', username, limit, loadMoreKey);
  }

  private async getUserRelationList(path: string, username: string, limit: number,
    loadMoreKey: Object | null): Promise<UserListPage> {
    const body: Record<string, Object> = { 'username': username, 'limit': limit };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, path, body);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const users: UserUi[] = [];
    for (const item of rawItems) {
      const user: UserUi = toUserUi(item as ApiUser);
      if (user.id !== '' || user.username !== '') {
        users.push(user);
      }
    }
    return { users: users, loadMoreKey: this.extractLoadMoreKey(root) };
  }

  async followUser(username: string): Promise<void> {
    const body: Record<string, Object> = {
      'sourcePageName': 11,
      'currentPageName': 11,
      'username': username
    };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/userRelation/follow', body);
    this.ensureOk(response);
  }

  async unfollowUser(username: string, ref: string = 'PROFILE_OTHER'): Promise<void> {
    const body: Record<string, Object> = {
      'currentPageName': 49,
      'username': username,
      'ref': ref,
      'sourcePageName': 49
    };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/userRelation/unfollow', body);
    this.ensureOk(response);
  }

  // 公开页面只读取元数据。独立请求不携带登录标识，不跟随跳转。
  private async publicPage(address: string): Promise<string> {
    const request = http.createHttp();
    try {
      const response = await request.request(address, {
        method: http.RequestMethod.GET, header: { 'Accept': 'text/html', 'User-Agent': WEB_UA },
        maxRedirects: 0, maxLimit: 1536 * 1024, connectTimeout: 4500, readTimeout: 6000,
        expectDataType: http.HttpDataType.STRING
      });
      return response.responseCode === 200 && typeof response.result === 'string' ? response.result : '';
    } catch (_) {
      // 预览请求失败时保留原链接，圈子页继续使用搜索资料。
      return '';
    } finally { request.destroy(); }
  }

  async mediaPreview(address: string): Promise<WebLink | null> {
    if (!isWebAddress(address) || !address.startsWith('https://') || !mediaSite(address) ||
      /\.(mp3|m4a|wav|mp4|m3u8)(?:[?#]|$)/i.test(address)) { return null; }
    const metadata = pageCard(address, await this.publicPage(address));
    return metadata.label || metadata.cover ? metadata : null;
  }

  async topicProfile(id: string, name: string): Promise<TopicUi | null> {
    try {
      const html = await this.publicPage('https://m.okjike.com/topics/' + encodeURIComponent(id));
      const match = /<script[^>]+id="__NEXT_DATA__"[^>]*>([\s\S]*?)<\/script>/.exec(html);
      if (match) {
        const root = JSON.parse(match[1]) as Record<string, Object>;
        const props = root['props'] as Record<string, Object>;
        const page = props['pageProps'] as Record<string, Object>;
        const topic = toTopicUi(page['topic'] as ApiTopic);
        if (topic.id === id) { return topic; }
      }
    } catch (_) {}
    const matches = await this.searchTopics(name);
    return matches.find((topic: TopicUi) => topic.id === id) ?? null;
  }

  // 圈子搜索：POST /1.0/users/topics/search
  async searchTopics(keyword: string): Promise<TopicUi[]> {
    const body: Record<string, Object> = { 'type': 'ALL', 'keywords': keyword, 'limit': 20 };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/users/topics/search', body);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const topics: TopicUi[] = [];
    for (const item of rawItems) {
      const topic: TopicUi = toTopicUi(item as ApiTopic);
      if (topic.id !== '') {
        topics.push(topic);
      }
    }
    return topics;
  }

  /* -------------------------- 动态流 -------------------------- */

  async getFollowingFeed(limit: number = 20, loadMoreKey: Object | null = null): Promise<FeedPage> {
    const body: Record<string, Object> = { 'limit': limit };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/personalUpdate/followingUpdates', body);
    this.ensureOk(response);
    return this.parseFeedPage(response.text, limit);
  }

  async getUserPosts(username: string, limit: number = 20, loadMoreKey: Object | null = null): Promise<FeedPage> {
    const body: Record<string, Object> = { 'username': username, 'limit': limit };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/personalUpdate/single', body);
    this.ensureOk(response);
    return this.parseFeedPage(response.text, limit);
  }

  async getTopicFeed(topicId: string, limit: number = 20, loadMoreKey: Object | null = null): Promise<FeedPage> {
    const body: Record<string, Object> = { 'topicId': topicId, 'limit': limit };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    let response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/topics/tabs/square/feed', body);
    if (response.status < 200 || response.status >= 300) {
      response = await this.authed(http.RequestMethod.POST, '/1.0/topics/tabs/selected/feed', body);
    }
    this.ensureOk(response);
    return this.parseFeedPage(response.text, limit);
  }

  // 动态广场推荐流：各圈子/板块混合推荐，按 loadMoreKey 翻页
  async getRecommendFeed(limit: number = 20, loadMoreKey: Object | null = null): Promise<FeedPage> {
    const body: Record<string, Object> = { 'limit': limit, 'trigger': 'auto' };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/recommendFeed/list', body);
    this.ensureOk(response);
    return this.parseFeedPage(response.text, limit);
  }

  private parseFeedPage(text: string, limit: number): FeedPage {
    const root: Object = this.parseObject(text);
    const rawItems: Object[] = this.extractObjectList(root);
    const posts: ApiPost[] = [];
    for (const item of rawItems) {
      const post: ApiPost = item as ApiPost;
      if (isPostLike(post)) {
        posts.push(post);
        if (posts.length >= limit) {
          break;
        }
      }
    }
    return { posts: posts, loadMoreKey: this.extractLoadMoreKey(root) };
  }

  async getPostDetail(id: string): Promise<PostUi> {
    const path: string = '/1.0/originalPosts/get?id=' + encodeURIComponent(id);
    const response: RawResponse = await this.authed(http.RequestMethod.GET, path, null);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const post: ApiPost | null = this.extractPost(root);
    if (post === null) {
      throw new Error('未找到该动态');
    }
    return toPostUi(post);
  }

  // 状态（Story）评论列表：与动态评论不同，走通用 /1.0/comments/list，targetType=STORY
  async getStoryComments(storyId: string, loadMoreKey: Object | null = null, order: string = 'LIKES'): Promise<CommentPage> {
    const body: Record<string, Object> = {
      'targetType': 'STORY',
      'targetId': storyId,
      'order': order === 'TIME' ? 'TIME' : 'LIKES',
      'limit': 20
    };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/comments/list', body);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const comments: CommentUi[] = [];
    for (const item of rawItems) {
      comments.push(toCommentUi(item as ApiComment));
    }
    return { comments: comments, loadMoreKey: this.extractLoadMoreKey(root) };
  }

  async getComments(postId: string, loadMoreKey: Object | null = null, targetType: string = 'ORIGINAL_POST',
    order: string = 'LIKES'): Promise<CommentPage> {
    const body: Record<string, Object> = {
      'targetType': targetType,
      'targetId': postId,
      'order': order === 'TIME' ? 'TIME' : 'LIKES',
      'limit': 20
    };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/comments/listPrimary', body);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const comments: CommentUi[] = [];
    for (const item of rawItems) {
      comments.push(toCommentUi(item as ApiComment));
    }
    return { comments: comments, loadMoreKey: this.extractLoadMoreKey(root) };
  }

  async likePost(id: string, like: boolean): Promise<void> {
    const path: string = like ? '/1.0/originalPosts/like' : '/1.0/originalPosts/unlike';
    const body: Record<string, Object> = { 'id': id };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, path, body);
    this.ensureOk(response);
  }

  // 评论点赞 / 取消点赞：POST /1.0/comments/like|unlike { targetType, id: commentId }
  async likeComment(commentId: string, like: boolean, targetType: string = 'ORIGINAL_POST'): Promise<void> {
    const path: string = like ? '/1.0/comments/like' : '/1.0/comments/unlike';
    const body: Record<string, Object> = { 'targetType': targetType, 'id': commentId };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, path, body);
    this.ensureOk(response);
  }

  async createPost(content: string, topicId: string, pictureKeys: string[] = []): Promise<void> {
    const body: Record<string, Object> = {
      'content': content,
      'pictureKeys': pictureKeys,
      'syncToPersonalUpdate': true
    };
    if (topicId !== '') {
      body['submitToTopic'] = topicId;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/originalPosts/create', body);
    this.ensureOk(response);
  }

  // 转发动态：可选配文 content；targetType 为 ORIGINAL_POST 或 REPOST（转发一条转发）
  async repostPost(targetId: string, content: string, targetType: string = 'ORIGINAL_POST'): Promise<void> {
    const body: Record<string, Object> = {
      'content': content,
      'syncComment': false,
      'targetId': targetId,
      'targetType': targetType
    };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/reposts/add', body);
    this.ensureOk(response);
  }

  async addComment(postId: string, content: string, replyToCommentId: string = '', pictureKeys: string[] = [], targetType: string = 'ORIGINAL_POST'): Promise<void> {
    const body: Record<string, Object> = {
      'targetType': targetType,
      'targetId': postId,
      'content': content,
      'syncToPersonalUpdates': false,
      'pictureKeys': pictureKeys,
      'force': false
    };
    if (replyToCommentId !== '') {
      body['replyToCommentId'] = replyToCommentId;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/comments/add', body);
    this.ensureOk(response);
  }

  /* -------------------------- 搜索 -------------------------- */

  async search(keyword: string): Promise<SearchResultUi> {
    const body: Record<string, Object> = { 'keyword': keyword, 'limit': 20 };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/search/integrate', body);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const posts: PostUi[] = [];
    const users: UserUi[] = [];
    const topicUis: TopicUi[] = [];
    for (const item of rawItems) {
      const rec: Record<string, Object> = item as Record<string, Object>;
      const rawType: Object = rec['type'];
      const type: string = typeof rawType === 'string' ? rawType as string : '';
      if (type === 'ORIGINAL_POST' || type === 'REPOST') {
        posts.push(toPostUi(item as ApiPost));
      } else if (type === 'USER') {
        users.push(toUserUi(item as ApiUser));
      } else if (type === 'TOPIC') {
        topicUis.push(toTopicUi(item as ApiTopic));
      }
    }
    return { posts: posts, users: users, topics: topicUis };
  }

  /* -------------------------- 通知 -------------------------- */

  async getNotifications(limit: number = 20, loadMoreKey: Object | null = null): Promise<NoticePage> {
    const body: Record<string, Object> = { 'limit': limit };
    if (loadMoreKey !== null) {
      body['loadMoreKey'] = loadMoreKey;
    }
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/notifications/list', body);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const items: NoticeUi[] = [];
    for (const item of rawItems) {
      items.push(toNoticeUi(item as ApiNotification));
    }
    return { items: items, loadMoreKey: this.extractLoadMoreKey(root) };
  }

  async getUnreadCount(): Promise<number> {
    const response: RawResponse = await this.authed(http.RequestMethod.GET, '/1.0/notifications/unread', null);
    if (response.status < 200 || response.status >= 300) {
      return 0;
    }
    const root: Record<string, Object> = this.parseObject(response.text) as Record<string, Object>;
    const data: Object = root['data'];
    if (typeof data === 'number') {
      return data as number;
    }
    if (typeof data === 'object' && data !== null) {
      const dataRec: Record<string, Object> = data as Record<string, Object>;
      const inner: Object = dataRec['data'];
      if (typeof inner === 'number') {
        return inner as number;
      }
      const count: Object = dataRec['count'];
      if (typeof count === 'number') {
        return count as number;
      }
    }
    const count2: Object = root['count'];
    if (typeof count2 === 'number') {
      return count2 as number;
    }
    return 0;
  }

  /* ------------------------------ 用户状态（Story） ------------------------------ */

  private async readStoryGroup(user: ApiUser): Promise<StoryGroupUi | null> {
    try {
      const stories = await this.getUserStories(user.username ?? '');
      return stories.length ? toStoryGroupUi(user, stories) : null;
    } catch (_) {
      return null;
    }
  }

  async getFollowingStories(): Promise<StoryGroupUi[]> {
    const response: RawResponse = await this.authed(http.RequestMethod.GET, '/1.0/stories/followingFeed', null);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const groups: StoryGroupUi[] = [];
    const seen = new Set<string>();
    const users: ApiUser[] = [];
    for (const item of rawItems) {
      const user = (item as Record<string, Object>)['user'] as ApiUser;
      if (!user || !user.username || seen.has(user.username)) { continue; }
      seen.add(user.username);
      users.push(user);
    }
    // 接口会重复返回同一作者。每人只请求一次，每批最多并行三个请求。
    for (let i = 0; i < users.length; i += 3) {
      const batch = users.slice(i, i + 3).map((user: ApiUser) => this.readStoryGroup(user));
      const results = await Promise.all(batch);
      for (const group of results) {
        if (group) { groups.push(group); }
      }
    }
    groups.sort((a: StoryGroupUi, b: StoryGroupUi): number => {
      const ta: number = Date.parse(a.latestAt);
      const tb: number = Date.parse(b.latestAt);
      if (!isNaN(ta) && !isNaN(tb) && ta !== tb) {
        return tb - ta;
      }
      if (a.latestAt === b.latestAt) {
        return 0;
      }
      return a.latestAt < b.latestAt ? 1 : -1;
    });
    return groups;
  }

  async getUserStories(username: string): Promise<StoryUi[]> {
    if (username.trim() === '') {
      return [];
    }
    const path: string = '/1.0/stories/listUserStories?username=' + encodeURIComponent(username);
    const response: RawResponse = await this.authed(http.RequestMethod.GET, path, null);
    this.ensureOk(response);
    const root: Object = this.parseObject(response.text);
    const rawItems: Object[] = this.extractObjectList(root);
    const stories: StoryUi[] = [];
    for (const item of rawItems) {
      const story: ApiStory = item as ApiStory;
      if (story.id !== undefined && story.id !== null && story.id !== '') {
        const ui: StoryUi = toStoryUi(story);
        if (ui.imageUrl !== '') {
          stories.push(ui);
        }
      }
    }
    return stories;
  }

  async likeStory(storyId: string, like: boolean): Promise<void> {
    if (storyId === '') {
      return;
    }
    const path: string = like ? '/1.0/stories/like' : '/1.0/stories/unlike';
    const body: Record<string, Object> = { 'id': storyId };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, path, body);
    this.ensureOk(response);
  }

  async markStoryRead(storyId: string): Promise<void> {
    if (storyId === '') {
      return;
    }
    const body: Record<string, Object> = {
      'id': storyId,
      'type': 'STORY'
    };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/stories/read', body);
    this.ensureOk(response);
  }

  async createStory(pictureKey: string, text: string): Promise<void> {
    if (pictureKey === '') {
      throw new Error('图片尚未上传完成');
    }
    const labels: string[] = [];
    const trimmed: string = text.trim();
    if (trimmed !== '') {
      labels.push(trimmed);
    }
    const silentIds: string[] = [];
    const body: Record<string, Object> = {
      'pictureKey': pictureKey,
      'isPrivate': false,
      'textLabels': labels,
      'silentMentionUserIds': silentIds
    };
    const response: RawResponse = await this.authed(http.RequestMethod.POST, '/1.0/stories/add', body);
    this.ensureOk(response);
  }

  private async sendUploadToken(): Promise<RawResponse> {
    const requestHandle: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Origin': WEB_ORIGIN,
        'Referer': WEB_ORIGIN + '/',
        'User-Agent': WEB_UA,
        'Accept': 'application/json, text/plain, */*',
        'Accept-Language': 'zh-CN,zh;q=0.9'
      };
      if (this.accessToken !== '') {
        headers['x-jike-access-token'] = this.accessToken;
      }
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 20000
      };
      const response: http.HttpResponse = await requestHandle.request(
        'https://upload.ruguoapp.com/token?bucket=jike&uploadType=PIC', options);
      let text: string = '';
      if (typeof response.result === 'string') {
        text = response.result;
      }
      return {
        status: Number(response.responseCode),
        text: text,
        headers: this.toHeaderMap(response.header)
      };
    } catch (err) {
      const error: Error = err as Error;
      throw new Error('获取上传凭证失败：' + (error.message !== undefined ? error.message : '未知错误'));
    } finally {
      requestHandle.destroy();
    }
  }

  async getUploadToken(): Promise<string> {
    let response: RawResponse = await this.sendUploadToken();
    if (response.status === 401) {
      const ok: boolean = await this.refreshOnce();
      if (ok) {
        response = await this.sendUploadToken();
      }
    }
    if (response.status === 401) {
      throw new Error('登录已失效，请到「我 → 设置」退出登录后重新登录');
    }
    if (response.status < 200 || response.status >= 300) {
      throw new Error(this.errorMessage(response));
    }
    const root: Object = this.parseObject(response.text);
    const rec: Record<string, Object> = root as Record<string, Object>;
    let token: Object = rec['uptoken'];
    if (token === undefined || token === null) {
      const data: Object = rec['data'];
      if (data !== undefined && data !== null && !Array.isArray(data)) {
        token = (data as Record<string, Object>)['uptoken'];
      }
    }
    if (typeof token === 'string' && token !== '') {
      return token;
    }
    throw new Error('未获取到图片上传凭证');
  }

  private asciiBytes(text: string): Uint8Array {
    const bytes: Uint8Array = new Uint8Array(text.length);
    for (let i = 0; i < text.length; i++) {
      bytes[i] = text.charCodeAt(i) & 0xFF;
    }
    return bytes;
  }

  // 通用图片上传：取七牛上传凭证，读取所选图片字节，按七牛标准 multipart 表单上传并取回文件 key
  async uploadImage(uri: string): Promise<string> {
    if (uri === '') {
      throw new Error('未选择图片');
    }
    const uploadToken: string = await this.getUploadToken();
    let fileBytes: Uint8Array = new Uint8Array(0);
    let srcFile: fs.File | null = null;
    try {
      srcFile = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const size: number = fs.statSync(srcFile.fd).size;
      if (size <= 0) {
        throw new Error('所选图片为空，请换一张图片');
      }
      if (size > 20 * 1024 * 1024) {
        throw new Error('图片过大，请选择 20MB 以内的图片');
      }
      const fileBuffer: ArrayBuffer = new ArrayBuffer(size);
      const readLen: number = fs.readSync(srcFile.fd, fileBuffer);
      if (readLen <= 0) {
        throw new Error('读取所选图片失败，请换一张图片');
      }
      fileBytes = new Uint8Array(fileBuffer, 0, readLen);
    } catch (err) {
      const e: Error = err as Error;
      if (e.message !== undefined &&
        (e.message.indexOf('所选图片') >= 0 || e.message.indexOf('图片过大') >= 0 || e.message.indexOf('读取所选图片失败') >= 0)) {
        throw e;
      }
      throw new Error('读取所选图片失败，请换一张图片重试');
    } finally {
      if (srcFile !== null) {
        try {
          fs.closeSync(srcFile);
        } catch (err) {
          // 忽略关闭文件失败
        }
      }
    }

    const boundary: string = '----JikeHarmonyStory' + Date.now();
    const prefix: string = '--' + boundary + '\r\n' +
      'Content-Disposition: form-data; name="token"\r\n\r\n' +
      uploadToken + '\r\n' +
      '--' + boundary + '\r\n' +
      'Content-Disposition: form-data; name="file"; filename="story.jpg"\r\n' +
      'Content-Type: image/jpeg\r\n\r\n';
    const suffix: string = '\r\n--' + boundary + '--\r\n';
    const prefixBytes: Uint8Array = this.asciiBytes(prefix);
    const suffixBytes: Uint8Array = this.asciiBytes(suffix);
    const bodyBytes: Uint8Array = new Uint8Array(prefixBytes.length + fileBytes.length + suffixBytes.length);
    bodyBytes.set(prefixBytes, 0);
    bodyBytes.set(fileBytes, prefixBytes.length);
    bodyBytes.set(suffixBytes, prefixBytes.length + fileBytes.length);

    const requestHandle: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'multipart/form-data; boundary=' + boundary,
        'Accept': 'application/json, text/plain, */*',
        'User-Agent': WEB_UA
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: bodyBytes.buffer as ArrayBuffer,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 60000
      };
      const response: http.HttpResponse = await requestHandle.request('https://upload.qiniup.com', options);
      const status: number = Number(response.responseCode);
      let text: string = '';
      if (typeof response.result === 'string') {
        text = response.result;
      }
      if (status < 200 || status >= 300) {
        const root: Record<string, Object> = this.parseObject(text) as Record<string, Object>;
        const errMsg: Object = root['error'];
        throw new Error('图片上传失败' + (typeof errMsg === 'string' && errMsg !== '' ? '：' + (errMsg as string) : ''));
      }
      const root: Record<string, Object> = this.parseObject(text) as Record<string, Object>;
      const key: Object = root['key'];
      if (typeof key === 'string' && key !== '') {
        return key;
      }
      throw new Error('图片上传结果缺少文件标识');
    } catch (err) {
      const e: Error = err as Error;
      if (e.message !== undefined && e.message.indexOf('图片上传') >= 0) {
        throw e;
      }
      throw new Error('图片上传失败：' + (e.message !== undefined ? e.message : '未知错误'));
    } finally {
      requestHandle.destroy();
    }
  }

  async uploadStoryImage(uri: string): Promise<string> {
    return this.uploadImage(uri);
  }
}
