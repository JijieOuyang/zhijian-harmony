/**
 * 把接口返回的 ISO-8601 时间转成“x 分钟前 / x 小时前 / 日期”的显示文本
 */
export function formatRelativeTime(iso: string): string {
  if (iso === '') {
    return '';
  }
  const time: number = Date.parse(iso);
  if (isNaN(time)) {
    return iso;
  }
  const now: number = Date.now();
  const diff: number = now - time;
  if (diff < 0) {
    return '刚刚';
  }
  const minutes: number = Math.floor(diff / 60000);
  if (minutes < 1) {
    return '刚刚';
  }
  if (minutes < 60) {
    return `${minutes}分钟前`;
  }
  const hours: number = Math.floor(minutes / 60);
  if (hours < 24) {
    return `${hours}小时前`;
  }
  const days: number = Math.floor(hours / 24);
  if (days < 7) {
    return `${days}天前`;
  }
  const d: Date = new Date(time);
  const month: number = d.getMonth() + 1;
  const day: number = d.getDate();
  const year: number = d.getFullYear();
  const currentYear: number = new Date().getFullYear();
  if (year === currentYear) {
    return `${month}月${day}日`;
  }
  return `${year}年${month}月${day}日`;
}