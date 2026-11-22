import { describe, it, expect } from '@ohos/hypium';
import { LocalDateLite } from '../../../main/ets/utils/LocalDateLite';

/** 核对纯日期账期算法的月末锚点边界。 */
export default function domainTest() {
  describe('SubnookDomain', () => {
    it('anchorDay31跨越二月后恢复到三月31日', 0, () => {
      const jan31 = new LocalDateLite(2025, 1, 31);
      const feb28 = jan31.plusMonthsWithAnchor(1, 31);
      const mar31 = feb28.plusMonthsWithAnchor(1, 31);
      expect(feb28.toIsoString()).assertEqual('2025-02-28');
      expect(mar31.toIsoString()).assertEqual('2025-03-31');
    });
    it('闰年二月保留29日锚点', 0, () => {
      const jan31 = new LocalDateLite(2024, 1, 31);
      expect(jan31.plusMonthsWithAnchor(1, 31).toIsoString()).assertEqual('2024-02-29');
    });
  });
}
