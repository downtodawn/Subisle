import { http } from '@kit.NetworkKit';

/** 美元基准汇率表；rates[币种] 表示每 1 美元可兑换的金额。 */
export class RateTable {
  rates: Map<string, number> = new Map<string, number>();
  updatedAt: number = 0;
  convert(amount: number, from: string, to: string): number {
    if (from === to) return amount;
    const source = this.rates.get(from); const target = this.rates.get(to);
    if (source === undefined || target === undefined || source <= 0) return amount;
    return amount / source * target;
  }
}

/** 汇率网络访问。每次请求结束都会销毁 HttpRequest 实例。 */
export class RatesManager {
  static readonly API: string = 'https://open.er-api.com/v6/latest/USD';
  static readonly STALE_MS: number = 24 * 60 * 60 * 1000;
  private table: RateTable = RatesManager.fallbackTable();
  private static instance: RatesManager = new RatesManager();

  static getInstance(): RatesManager { return RatesManager.instance; }

  get current(): RateTable { return this.table; }
  get updatedAt(): number { return this.table.updatedAt; }
  get isStale(): boolean { return Date.now() - this.table.updatedAt > RatesManager.STALE_MS; }

  async refresh(): Promise<RateTable> {
    const request = http.createHttp();
    try {
      const response = await request.request(RatesManager.API, { method: http.RequestMethod.GET, connectTimeout: 15000, readTimeout: 15000 });
      if (response.responseCode < 200 || response.responseCode >= 300 || typeof response.result !== 'string') {
        throw new Error('汇率接口请求失败');
      }
      const parsed = JSON.parse(response.result) as Record<string, Object>;
      if (parsed['result'] !== 'success') throw new Error('汇率接口返回失败');
      const rawRates = parsed['rates'] as Record<string, Object>;
      const rates = new Map<string, number>();
      for (const code of Object.keys(rawRates)) {
        const rate = Number(rawRates[code]);
        if (Number.isFinite(rate) && rate > 0) rates.set(code, rate);
      }
      const table = new RateTable(); table.rates = rates; table.updatedAt = Date.now();
      this.table = table;
      return table;
    } finally { request.destroy(); }
  }

  async refreshIfStale(): Promise<void> { if (this.isStale) await this.refresh(); }

  private static fallbackTable(): RateTable {
    const table = new RateTable();
    table.rates.set('USD', 1); table.rates.set('CNY', 7.2); table.rates.set('HKD', 7.8);
    table.rates.set('TWD', 32); table.rates.set('JPY', 150); table.rates.set('SGD', 1.35); table.updatedAt = 0;
    table.rates.set('EUR', 0.92);
    return table;
  }
}
