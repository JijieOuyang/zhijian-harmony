export const PROJECT_ADDRESS: string = 'https://github.com/JijieOuyang/zhijian-harmony';

export interface WebLink {
  address: string;
  label: string;
  cover?: string;
  source?: string;
}

export interface CompactBody {
  mentions?: MentionRef[];
  text: string;
  links: WebLink[];
}

export function isWebAddress(address: string): boolean {
  if (!address || /[\s\\\x00-\x1f\x7f]/.test(address)) { return false; }
  const parts = /^https?:\/\/(\[[0-9a-f:.]+\]|[^/?#@:%[\]]+)(?::(\d{1,5}))?(?:[/?#].*)?$/i.exec(address);
  return !!parts && (!parts[2] || Number(parts[2]) <= 65535);
}

export function addressHost(address: string): string {
  return (address.split('/')[2] || '').split(/[?#]/)[0];
}

function trimAddress(matched: string): string {
  let url = matched.replace(/[.,;!]+$/, '');
  const excess = url.split(')').length - url.split('(').length;
  for (let i = 0; i < excess && url.endsWith(')'); i++) { url = url.slice(0, -1); }
  return url;
}

export function firstWebAddress(text: string): string {
  const match = text.match(/https?:\/\/[^\s<>"“”，。；！、）】》」]+/i);
  if (!match) { return ''; }
  const url = trimAddress(match[0]);
  return isWebAddress(url) ? url : '';
}

// 保留原始正文用于复制、转发。只压缩展示内容，同一个地址只出现一次。
export function compactBody(raw: string, address: string = '', title: string = '', video: string = ''): CompactBody {
  const links: WebLink[] = [];
  const seen = new Set<string>();
  const caption = title.trim();
  const add = (url: string): void => {
    if (!isWebAddress(url) || seen.has(url) || url === video) { return; }
    seen.add(url);
    const named = url === address && caption && !/^https?:\/\//i.test(caption);
    links.push({ address: url, label: named ? caption : addressHost(url) });
  };
  const text = raw.replace(/https?:\/\/[^\s<>"“”，。；！、）】》」]+/gi, (matched: string): string => {
    const url = trimAddress(matched);
    if (!isWebAddress(url)) { return matched; }
    add(url);
    return matched.slice(url.length);
  }).trim();
  add(address);
  const duplicate = links.length === 1 && (text === links[0].label || /^[。，、；.!]+$/.test(text));
  return { text: duplicate ? '' : text, links: links };
}

export interface MentionRef {
  avatar?: string;
  name: string;
  username: string;
}

export interface TextPiece {
  avatar?: string;
  value: string;
  mention: boolean;
  username: string;
}

// 优先使用接口绑定的用户，昵称允许空格。纯文本提及由用户点击时再解析。
export function commentPieces(text: string, people: MentionRef[] = []): TextPiece[] {
  const pieces: TextPiece[] = [];
  let start = 0;
  for (let i = 0; i < text.length; i++) {
    if (text[i] !== '@' || (i > 0 && /[a-z0-9._%+-]/i.test(text[i - 1]))) { continue; }
    const rest = text.slice(i + 1);
    let name = '';
    let username = '';
    let label = '';
    let avatar = '';
    for (const person of people) {
      for (const alias of [person.name, person.username]) {
        if (!alias || !rest.startsWith(alias) || /[a-zA-Z0-9_-]/.test(rest.charAt(alias.length))) { continue; }
        if (alias.length > name.length) {
          name = alias;
          label = person.name;
          username = person.username;
          avatar = person.avatar || '';
        } else if (name === alias && username !== person.username) {
          label = '';
          username = '';
          avatar = '';
        } else if (name === alias && !avatar) {
          avatar = person.avatar || '';
        }
      }
    }
    if (!name) {
      const found = /^[\u3400-\u9fffA-Za-z0-9_-]{1,48}/.exec(rest);
      if (!found) { continue; }
      name = found[0];
    }
    if (start < i) { pieces.push({ value: text.slice(start, i), mention: false, username: '' }); }
    pieces.push({ value: '@' + (label || name), mention: true, username: username, avatar: avatar });
    i += name.length;
    start = i + 1;
  }
  if (start < text.length) { pieces.push({ value: text.slice(start), mention: false, username: '' }); }
  return pieces;
}

export function mediaSite(url: string): string {
  const host = addressHost(url).toLowerCase();
  if (/^(www\.)?(xiaoyuzhoufm\.com|podcasts\.apple\.com|ximalaya\.com)$/.test(host)) { return '播客'; }
  if (/^(music\.163\.com|y\.qq\.com|music\.apple\.com|open\.spotify\.com|music\.youtube\.com)$/.test(host)) { return '音乐'; }
  return '';
}

function readable(value: string): string {
  return value.replace(/&amp;/gi, '&').replace(/&quot;/gi, '"').replace(/&#39;/g, "'")
    .replace(/&lt;/gi, '<').replace(/&gt;/gi, '>').replace(/\s+/g, ' ').trim();
}

export function pageCard(address: string, html: string): WebLink {
  const tags: string[] = html.slice(0, 240000).match(/<meta\b[^>]{1,4096}>/gi) ?? [];
  let title = '';
  let image = '';
  for (const tag of tags) {
    const key = /(?:property|name)\s*=\s*["'](?:og|twitter):(title|image)["']/i.exec(tag);
    const value = /\bcontent\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(tag);
    if (!key || !value) { continue; }
    const content = readable(value[1] || value[2] || '');
    if (key[1].toLowerCase() === 'title' && !title) { title = content; }
    if (key[1].toLowerCase() === 'image' && !image && isWebAddress(content) && content.startsWith('https://')) {
      image = content;
    }
  }
  const fallback = /<title[^>]*>([^<]{1,512})<\/title>/i.exec(html);
  return { address: address, label: (title || (fallback ? readable(fallback[1]) : '')).slice(0, 160),
    cover: image, source: mediaSite(address) || addressHost(address) };
}
