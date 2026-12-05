/**
 * 预设品牌图标（本地静态资源，512×512 PNG，来自各自官方 App Store 图标）。
 * 抓取方式：https://itunes.apple.com/search 取 artworkUrl512（cn 直连 / us 走本机代理）。
 * 拿不到官方图的（华为音乐、DSH Token、流云音盒、不背单词）用「品牌色 + 首字」自制兜底。
 */
const ICONS: Map<string, Resource> = new Map<string, Resource>();
ICONS.set('google_ai_pro', $rawfile('presets/google_ai_pro.png'));
ICONS.set('chatgpt_plus', $rawfile('presets/chatgpt_plus.png'));
ICONS.set('dsh_token', $rawfile('presets/dsh_token.png'));
ICONS.set('claude', $rawfile('presets/claude.png'));
ICONS.set('grok', $rawfile('presets/grok.png'));
ICONS.set('doubao', $rawfile('presets/doubao.png'));
ICONS.set('perplexity', $rawfile('presets/perplexity.png'));
ICONS.set('kimi', $rawfile('presets/kimi.png'));
ICONS.set('liuyun_music', $rawfile('presets/liuyun_music.png'));
ICONS.set('qq_music', $rawfile('presets/qq_music.png'));
ICONS.set('netease_music', $rawfile('presets/netease_music.png'));
ICONS.set('huawei_music', $rawfile('presets/huawei_music.png'));
ICONS.set('apple_music', $rawfile('presets/apple_music.png'));
ICONS.set('spotify', $rawfile('presets/spotify.png'));
ICONS.set('kugou', $rawfile('presets/kugou.png'));
ICONS.set('qishui_music', $rawfile('presets/qishui_music.png'));
ICONS.set('bilibili', $rawfile('presets/bilibili.png'));
ICONS.set('iqiyi', $rawfile('presets/iqiyi.png'));
ICONS.set('tencent_video', $rawfile('presets/tencent_video.png'));
ICONS.set('youku', $rawfile('presets/youku.png'));
ICONS.set('mango_tv', $rawfile('presets/mango_tv.png'));
ICONS.set('netflix', $rawfile('presets/netflix.png'));
ICONS.set('youtube', $rawfile('presets/youtube.png'));
ICONS.set('disney_plus', $rawfile('presets/disney_plus.png'));
ICONS.set('google_one', $rawfile('presets/google_one.png'));
ICONS.set('baidu_netdisk', $rawfile('presets/baidu_netdisk.png'));
ICONS.set('quark_netdisk', $rawfile('presets/quark_netdisk.png'));
ICONS.set('aliyun_drive', $rawfile('presets/aliyun_drive.png'));
ICONS.set('xunlei', $rawfile('presets/xunlei.png'));
ICONS.set('115_disk', $rawfile('presets/115_disk.png'));
ICONS.set('onedrive', $rawfile('presets/onedrive.png'));
ICONS.set('dropbox', $rawfile('presets/dropbox.png'));
ICONS.set('taobao', $rawfile('presets/taobao.png'));
ICONS.set('jd', $rawfile('presets/jd.png'));
ICONS.set('meituan', $rawfile('presets/meituan.png'));
ICONS.set('sams_club', $rawfile('presets/sams_club.png'));
ICONS.set('pinduoduo', $rawfile('presets/pinduoduo.png'));
ICONS.set('hema', $rawfile('presets/hema.png'));
ICONS.set('amazon', $rawfile('presets/amazon.png'));
ICONS.set('vipshop', $rawfile('presets/vipshop.png'));
ICONS.set('x', $rawfile('presets/x.png'));
ICONS.set('telegram', $rawfile('presets/telegram.png'));
ICONS.set('qq', $rawfile('presets/qq.png'));
ICONS.set('wechat', $rawfile('presets/wechat.png'));
ICONS.set('weibo', $rawfile('presets/weibo.png'));
ICONS.set('xiaohongshu', $rawfile('presets/xiaohongshu.png'));
ICONS.set('discord', $rawfile('presets/discord.png'));
ICONS.set('zhihu', $rawfile('presets/zhihu.png'));
ICONS.set('naruto', $rawfile('presets/naruto.png'));
ICONS.set('brawl_stars', $rawfile('presets/brawl_stars.png'));
ICONS.set('honor_of_kings', $rawfile('presets/honor_of_kings.png'));
ICONS.set('peacekeeper', $rawfile('presets/peacekeeper.png'));
ICONS.set('genshin', $rawfile('presets/genshin.png'));
ICONS.set('tft_mobile', $rawfile('presets/tft_mobile.png'));
ICONS.set('steam', $rawfile('presets/steam.png'));
ICONS.set('playstation', $rawfile('presets/playstation.png'));
ICONS.set('bubei', $rawfile('presets/bubei.png'));
ICONS.set('anki', $rawfile('presets/anki.png'));
ICONS.set('duolingo', $rawfile('presets/duolingo.png'));
ICONS.set('weread', $rawfile('presets/weread.png'));
ICONS.set('notion', $rawfile('presets/notion.png'));
ICONS.set('wps', $rawfile('presets/wps.png'));
ICONS.set('eudic', $rawfile('presets/eudic.png'));
ICONS.set('goodnotes', $rawfile('presets/goodnotes.png'));
ICONS.set('12306', $rawfile('presets/12306.png'));
ICONS.set('didi', $rawfile('presets/didi.png'));
ICONS.set('ctrip', $rawfile('presets/ctrip.png'));
ICONS.set('amap', $rawfile('presets/amap.png'));
ICONS.set('fliggy', $rawfile('presets/fliggy.png'));
ICONS.set('qunar', $rawfile('presets/qunar.png'));
ICONS.set('tongcheng', $rawfile('presets/tongcheng.png'));
ICONS.set('hellobike', $rawfile('presets/hellobike.png'));
// 网络服务（2026-12-05 新增，本地资源）
ICONS.set('leishen_accel', $rawfile('presets/leishen_accel.png'));
ICONS.set('uu_accel', $rawfile('presets/uu_accel.png'));
ICONS.set('nice_vpn', $rawfile('presets/nice_vpn.png'));
ICONS.set('mesl_vpn', $rawfile('presets/mesl_vpn.png'));

const FALLBACK: Resource = $rawfile('presets/liuyun_music.png');

/** 该预设是否有本地品牌图标 */
export function hasPresetIcon(key: string): boolean {
  return ICONS.has(key);
}

/** 取预设图标（一定返回 Resource；没有时给通用兜底图） */
export function presetIcon(key: string): Resource {
  const res: Resource | undefined = ICONS.get(key);
  return res === undefined ? FALLBACK : res;
}
