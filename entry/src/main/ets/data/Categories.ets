/** 订阅分类：全量列表 + 柔和色（浅色/深色模式下都清晰、彼此有区分度）。 */
export const ALL_CATEGORIES: string[] = [
  'AI', '音乐', '影视', '云存储', '购物', '社交', '游戏', '学习', '出行', '梯子', '网络服务', '其他'
];

const CATEGORY_COLORS: Record<string, string> = {
  'AI': '#A855F7',
  '音乐': '#0D9488',
  '影视': '#8B5CF6',
  '云存储': '#0EA5E9',
  '购物': '#3B82F6',
  '社交': '#D97706',
  '游戏': '#EC4899',
  '学习': '#65A30D',
  '出行': '#0284C7',
  '梯子': '#14B8A6',
  '网络服务': '#2563EB',
  '其他': '#64748B'
};

/** 渐变末端色（同色系提亮/加深，保持与起始色一致观感） */
const CATEGORY_END_COLORS: Record<string, string> = {
  'AI': '#C084FC',
  '音乐': '#14B8A6',
  '影视': '#7C3AED',
  '云存储': '#38BDF8',
  '购物': '#60A5FA',
  '社交': '#EA580C',
  '游戏': '#DB2777',
  '学习': '#84CC16',
  '出行': '#0EA5E9',
  '梯子': '#2DD4BF',
  '网络服务': '#3B82F6',
  '其他': '#94A3B8'
};

export function categoryEndColor(name: string): string {
  return CATEGORY_END_COLORS[name] ?? CATEGORY_COLORS[name] ?? '#0F9D8A';
}

export function categoryColor(name: string): string {
  return CATEGORY_COLORS[name] ?? '#0F9D8A';
}
