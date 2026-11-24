/**
 * 预设品牌图标（本地静态资源，512×512 PNG，来自各自官方 App Store 图标）。
 * 生成方式：苹果公开查询接口 https://itunes.apple.com/search 取 artworkUrl512 → 本机转 PNG。
 * 拿不到官方图的（华为音乐（App Store 无此 App）、DSH Token、流云音盒子、任意词书）
 * 用「品牌色 + 首字」自制图标兜底，保证界面不出现破图。
 */
const ICONS: Map<string, Resource> = new Map<string, Resource>();
ICONS.set('google_ai_pro', $rawfile('presets/google_ai_pro.png'));
ICONS.set('chatgpt_plus', $rawfile('presets/chatgpt_plus.png'));
ICONS.set('dsh_token', $rawfile('presets/dsh_token.png'));
ICONS.set('liuyun_music', $rawfile('presets/liuyun_music.png'));
ICONS.set('qq_music', $rawfile('presets/qq_music.png'));
ICONS.set('netease_music', $rawfile('presets/netease_music.png'));
ICONS.set('huawei_music', $rawfile('presets/huawei_music.png'));
ICONS.set('bilibili', $rawfile('presets/bilibili.png'));
ICONS.set('iqiyi', $rawfile('presets/iqiyi.png'));
ICONS.set('google_one', $rawfile('presets/google_one.png'));
ICONS.set('baidu_netdisk', $rawfile('presets/baidu_netdisk.png'));
ICONS.set('quark_netdisk', $rawfile('presets/quark_netdisk.png'));
ICONS.set('taobao', $rawfile('presets/taobao.png'));
ICONS.set('jd', $rawfile('presets/jd.png'));
ICONS.set('meituan', $rawfile('presets/meituan.png'));
ICONS.set('sams_club', $rawfile('presets/sams_club.png'));
ICONS.set('x', $rawfile('presets/x.png'));
ICONS.set('telegram', $rawfile('presets/telegram.png'));
ICONS.set('qq', $rawfile('presets/qq.png'));
ICONS.set('naruto', $rawfile('presets/naruto.png'));
ICONS.set('brawl_stars', $rawfile('presets/brawl_stars.png'));
ICONS.set('bubei', $rawfile('presets/bubei.png'));
ICONS.set('12306', $rawfile('presets/12306.png'));
ICONS.set('didi', $rawfile('presets/didi.png'));
ICONS.set('ctrip', $rawfile('presets/ctrip.png'));
ICONS.set('any_wordbook', $rawfile('presets/any_wordbook.png'));

const FALLBACK: Resource = $rawfile('presets/any_wordbook.png');

/** 该预设是否有本地品牌图标 */
export function hasPresetIcon(key: string): boolean {
  return ICONS.has(key);
}

/** 取预设图标（一定返回 Resource；没有时给通用兜底图） */
export function presetIcon(key: string): Resource {
  const res: Resource | undefined = ICONS.get(key);
  return res === undefined ? FALLBACK : res;
}
