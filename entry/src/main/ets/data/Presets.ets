/** 订阅软件预设。 */
export interface PresetApp {
  key: string; name: string; category: string; color: string; short: string;
  cycleUnit?: string; cycleCount?: number;
}
/**
 * 合规代码开关（仅代码层，不在任何 UI 暴露）：
 * true  = 自用 / GitHub 版，展示全部 4 个「网络服务」预设
 * false = 应用市场上架版，仅隐藏 Nice / MESL 的新建入口（不影响已录入的历史数据）
 */
export const SHOW_EXTRA_PRESETS: boolean = true;
const MARKET_HIDDEN_KEYS: string[] = ['nice_vpn', 'mesl_vpn'];

export const PRESET_APPS: PresetApp[] = [
  { key: 'google_ai_pro', name: 'Google AI Pro', category: 'AI', color: '#4285F4', short: 'G' },
  { key: 'chatgpt_plus', name: 'ChatGPT Plus', category: 'AI', color: '#10A37F', short: 'C' },
  { key: 'dsh_token', name: 'DSH Token', category: 'AI', color: '#4F46E5', short: 'D' },
  { key: 'claude', name: 'Claude', category: 'AI', color: '#D97757', short: 'C' },
  { key: 'grok', name: 'Grok', category: 'AI', color: '#000000', short: 'G' },
  { key: 'doubao', name: '豆包', category: 'AI', color: '#1664FF', short: '豆' },
  { key: 'perplexity', name: 'Perplexity', category: 'AI', color: '#20808D', short: 'P' },
  { key: 'kimi', name: 'Kimi', category: 'AI', color: '#111111', short: 'K' },
  { key: 'liuyun_music', name: '流云音盒', category: '音乐', color: '#0EA5E9', short: '流' },
  { key: 'qq_music', name: 'QQ音乐', category: '音乐', color: '#31C27C', short: 'Q' },
  { key: 'netease_music', name: '网易云音乐', category: '音乐', color: '#C20C0C', short: '网' },
  { key: 'huawei_music', name: '华为音乐', category: '音乐', color: '#CF0A2C', short: '华' },
  { key: 'apple_music', name: 'Apple Music', category: '音乐', color: '#FA243C', short: 'A' },
  { key: 'spotify', name: 'Spotify', category: '音乐', color: '#1DB954', short: 'S' },
  { key: 'kugou', name: '酷狗音乐', category: '音乐', color: '#0BA6FF', short: '酷' },
  { key: 'qishui_music', name: '汽水音乐', category: '音乐', color: '#00C4A7', short: '汽' },
  { key: 'bilibili', name: '哔哩哔哩大会员', category: '影视', color: '#FB7299', short: 'B' },
  { key: 'iqiyi', name: '爱奇艺VIP', category: '影视', color: '#00BE06', short: '爱' },
  { key: 'tencent_video', name: '腾讯视频', category: '影视', color: '#FF6A00', short: '腾' },
  { key: 'youku', name: '优酷视频', category: '影视', color: '#1A9BFF', short: '优' },
  { key: 'mango_tv', name: '芒果TV', category: '影视', color: '#FF5A00', short: '芒' },
  { key: 'netflix', name: 'Netflix', category: '影视', color: '#E50914', short: 'N' },
  { key: 'youtube', name: 'YouTube', category: '影视', color: '#FF0000', short: 'Y' },
  { key: 'disney_plus', name: 'Disney+', category: '影视', color: '#113CCF', short: 'D' },
  { key: 'google_one', name: 'Google One', category: '云存储', color: '#34A853', short: 'G' },
  { key: 'baidu_netdisk', name: '百度网盘会员', category: '云存储', color: '#06A7FF', short: '百' },
  { key: 'quark_netdisk', name: '夸克网盘会员', category: '云存储', color: '#7B68EE', short: '夸' },
  { key: 'aliyun_drive', name: '阿里云盘', category: '云存储', color: '#4C6EF5', short: '阿' },
  { key: 'xunlei', name: '迅雷', category: '云存储', color: '#1C7BF5', short: '迅' },
  { key: '115_disk', name: '115网盘', category: '云存储', color: '#2C8EF7', short: '115' },
  { key: 'onedrive', name: 'OneDrive', category: '云存储', color: '#0078D4', short: 'O' },
  { key: 'dropbox', name: 'Dropbox', category: '云存储', color: '#0061FF', short: 'D' },
  { key: 'taobao', name: '淘宝', category: '购物', color: '#FF5000', short: '淘' },
  { key: 'jd', name: '京东', category: '购物', color: '#E1251B', short: '京' },
  { key: 'meituan', name: '美团', category: '购物', color: '#FFD100', short: '美' },
  { key: 'sams_club', name: '山姆会员商店', category: '购物', color: '#0067B1', short: '山' },
  { key: 'pinduoduo', name: '拼多多', category: '购物', color: '#E22E2E', short: '拼' },
  { key: 'hema', name: '盒马', category: '购物', color: '#00A6A6', short: '盒' },
  { key: 'amazon', name: '亚马逊', category: '购物', color: '#FF9900', short: 'a' },
  { key: 'vipshop', name: '唯品会', category: '购物', color: '#E4007F', short: '唯' },
  { key: 'x', name: 'X', category: '社交', color: '#000000', short: 'X' },
  { key: 'telegram', name: 'Telegram', category: '社交', color: '#0088CC', short: 'T' },
  { key: 'qq', name: 'QQ会员', category: '社交', color: '#0099FF', short: 'Q' },
  { key: 'wechat', name: '微信', category: '社交', color: '#07C160', short: '微' },
  { key: 'weibo', name: '微博', category: '社交', color: '#E6162D', short: '博' },
  { key: 'xiaohongshu', name: '小红书', category: '社交', color: '#FF2442', short: '小' },
  { key: 'discord', name: 'Discord', category: '社交', color: '#5865F2', short: 'D' },
  { key: 'zhihu', name: '知乎', category: '社交', color: '#0084FF', short: '知' },
  { key: 'naruto', name: '火影忍者', category: '游戏', color: '#FF6B00', short: '火' },
  { key: 'brawl_stars', name: '荒野乱斗', category: '游戏', color: '#F7B52C', short: '荒' },
  { key: 'honor_of_kings', name: '王者荣耀', category: '游戏', color: '#FFB300', short: '王' },
  { key: 'peacekeeper', name: '和平精英', category: '游戏', color: '#F5A623', short: '和' },
  { key: 'genshin', name: '原神', category: '游戏', color: '#4A90D9', short: '原' },
  { key: 'tft_mobile', name: '金铲铲之战', category: '游戏', color: '#F2C14E', short: '金' },
  { key: 'steam', name: 'Steam', category: '游戏', color: '#1B2838', short: 'S' },
  { key: 'playstation', name: 'PlayStation', category: '游戏', color: '#003791', short: 'P' },
  { key: 'bubei', name: '不背单词会员', category: '学习', color: '#FF6B6B', short: '不' },
  { key: 'anki', name: 'Anki', category: '学习', color: '#2B7BE4', short: 'A' },
  { key: 'duolingo', name: '多邻国', category: '学习', color: '#58CC02', short: '多' },
  { key: 'weread', name: '微信读书', category: '学习', color: '#1E88E5', short: '读' },
  { key: 'notion', name: 'Notion', category: '学习', color: '#000000', short: 'N' },
  { key: 'wps', name: 'WPS', category: '学习', color: '#E53935', short: 'W' },
  { key: 'eudic', name: '欧路词典', category: '学习', color: '#2E7D32', short: '欧' },
  { key: 'goodnotes', name: 'Goodnotes', category: '学习', color: '#34C759', short: 'G' },
  { key: '12306', name: '铁路12306', category: '出行', color: '#2C68B0', short: '铁' },
  { key: 'didi', name: '滴滴', category: '出行', color: '#FF7F41', short: '滴' },
  { key: 'ctrip', name: '携程旅行', category: '出行', color: '#287DFA', short: '携' },
  { key: 'amap', name: '高德地图', category: '出行', color: '#0091FF', short: '高' },
  { key: 'fliggy', name: '飞猪旅行', category: '出行', color: '#FFC300', short: '飞' },
  { key: 'qunar', name: '去哪儿旅行', category: '出行', color: '#00B4D8', short: '去' },
  { key: 'tongcheng', name: '同程旅行', category: '出行', color: '#00A0E9', short: '同' },
  { key: 'hellobike', name: '哈啰', category: '出行', color: '#00C389', short: '哈' },
  // ── 网络服务（2026-12-05 新增）──
  { key: 'leishen_accel', name: '雷神加速器', category: '网络服务', color: '#111318', short: '雷', cycleUnit: 'MONTH', cycleCount: 1 },
  { key: 'uu_accel', name: 'UU加速器', category: '网络服务', color: '#1677FF', short: 'UU', cycleUnit: 'MONTH', cycleCount: 1 },
  { key: 'nice_vpn', name: 'Nice', category: '网络服务', color: '#2B6BFF', short: 'N', cycleUnit: 'MONTH', cycleCount: 1 },
  { key: 'mesl_vpn', name: 'MESL', category: '网络服务', color: '#111318', short: 'M', cycleUnit: 'MONTH', cycleCount: 1 }
];
export function presetsByCategory(cat: string): PresetApp[] {
  return PRESET_APPS.filter((item: PresetApp) => item.category === cat);
}
export function findPreset(key: string): PresetApp | undefined {
  return PRESET_APPS.find((item: PresetApp) => item.key === key);
}

/** 新建订阅时可选的预设列表：SHOW_EXTRA_PRESETS=false 时隐藏 Nice / MESL。 */
export function visiblePresets(): PresetApp[] {
  if (SHOW_EXTRA_PRESETS) return PRESET_APPS;
  return PRESET_APPS.filter((item: PresetApp) => MARKET_HIDDEN_KEYS.indexOf(item.key) < 0);
}
