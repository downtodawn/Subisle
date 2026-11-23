/** 支持的显示货币。 */
export interface CurrencyInfo {
  code: string;
  name: string;
  symbol: string;
  decimals: number;
}
export const CURRENCIES: CurrencyInfo[] = [
  { code: 'CNY', name: '人民币', symbol: 'CN¥', decimals: 2 },
  { code: 'HKD', name: '港币', symbol: 'HK$', decimals: 2 },
  { code: 'TWD', name: '台币', symbol: 'NT$', decimals: 2 },
  { code: 'JPY', name: '日元', symbol: 'JP¥', decimals: 0 },
  { code: 'SGD', name: '新加坡元', symbol: 'S$', decimals: 2 },
  { code: 'USD', name: '美元', symbol: 'US$', decimals: 2 }
];
export function formatAmount(value: number, code: string): string {
  const info = CURRENCIES.find((item: CurrencyInfo) => item.code === code);
  const decimals = info === undefined ? 2 : info.decimals;
  const symbol = info === undefined ? code : info.symbol;
  // 防御：NaN / Infinity / 超大数（数据异常时不要显示天文数字）
  if (!Number.isFinite(value)) return `${symbol}0`;
  if (Math.abs(value) >= 1e13) return `${symbol}--`;
  const sign = value < 0 ? '-' : '';
  const parts = Math.abs(value).toFixed(decimals).split('.');
  const integer = parts[0] === undefined ? '0' : parts[0];
  const grouped = integer.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  const fraction = parts.length > 1 ? `.${parts[1]}` : '';
  return `${sign}${symbol}${grouped}${fraction}`;
}
export function currencyName(code: string): string {
  const info = CURRENCIES.find((item: CurrencyInfo) => item.code === code);
  return info === undefined ? code : info.name;
}
