export const PROJECT_ADDRESS: string = 'https://github.com/jiaxuanrushi/zhijian-harmony';

export interface WebLink {
  address: string;
  label: string;
}

export interface CompactBody {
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
