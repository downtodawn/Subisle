/** 订阅软件预设。 */
export interface PresetApp {
  key: string; name: string; category: string; color: string; short: string;
  cycleUnit?: string; cycleCount?: number;
}
export const PRESET_APPS: PresetApp[] = [
  { key: 'google_ai_pro', name: 'Google AI Pro', category: 'AI', color: '#4285F4', short: 'G' },
  { key: 'chatgpt_plus', name: 'ChatGPT Plus', category: 'AI', color: '#10A37F', short: 'C' },
  { key: 'dsh_token', name: 'DSH Token', category: 'AI', color: '#4F46E5', short: 'D' },
  { key: 'liuyun_music_box', name: '流云音盒子', category: '音乐', color: '#0EA5E9', short: '流' },
  { key: 'qq_music', name: 'QQ音乐', category: '音乐', color: '#31C27C', short: 'Q' },
  { key: 'netease_cloud_music', name: '网易云音乐', category: '音乐', color: '#C20C0C', short: '网' },
  { key: 'huawei_music', name: '华为音乐', category: '音乐', color: '#CF0A2C', short: '华' },
  { key: 'bilibili_vip', name: '哔哩哔哩大会员', category: '影视', color: '#FB7299', short: 'B' },
  { key: 'iqiyi_vip', name: '爱奇艺VIP', category: '影视', color: '#00BE06', short: '爱' },
  { key: 'google_one', name: 'Google One', category: '云存储', color: '#34A853', short: 'G' },
  { key: 'baidu_netdisk_vip', name: '百度网盘会员', category: '云存储', color: '#06A7FF', short: '百' },
  { key: 'quark_netdisk_vip', name: '夸克网盘会员', category: '云存储', color: '#7B68EE', short: '夸' },
  { key: 'taobao', name: '淘宝', category: '购物', color: '#FF5000', short: '淘' },
  { key: 'jd', name: '京东', category: '购物', color: '#E1251B', short: '京' },
  { key: 'meituan', name: '美团', category: '购物', color: '#FFD100', short: '美' },
  { key: 'sam', name: '山姆', category: '购物', color: '#0067B1', short: '山' },
  { key: 'x', name: 'X', category: '社交', color: '#000000', short: 'X' },
  { key: 'telegram', name: 'Telegram', category: '社交', color: '#0088CC', short: 'T' },
  { key: 'qq_vip', name: 'QQ会员', category: '社交', color: '#0099FF', short: 'Q' },
  { key: 'naruto', name: '火影', category: '游戏', color: '#FF6B00', short: '火' },
  { key: 'brawl_stars', name: '荒野乱斗', category: '游戏', color: '#F7B52C', short: '荒' },
  { key: 'bu_beidanci_vip', name: '不背单词会员', category: '学习', color: '#FF6B6B', short: '不' },
  { key: 'any_wordbook', name: '任意词书', category: '学习', color: '#6366F1', short: '任' },
  { key: 'railway_12306', name: '铁路12306', category: '旅游/出行', color: '#2C68B0', short: '铁' },
  { key: 'didi', name: '滴滴', category: '旅游/出行', color: '#FF7F41', short: '滴' },
  { key: 'ctrip', name: '携程旅行', category: '旅游/出行', color: '#287DFA', short: '携' }
];
export function presetsByCategory(cat: string): PresetApp[] {
  return PRESET_APPS.filter((item: PresetApp) => item.category === cat);
}
export function findPreset(key: string): PresetApp | undefined {
  return PRESET_APPS.find((item: PresetApp) => item.key === key);
}
