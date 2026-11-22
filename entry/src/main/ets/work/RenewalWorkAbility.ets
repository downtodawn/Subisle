import WorkSchedulerExtensionAbility from '@ohos.WorkSchedulerExtensionAbility';
import { workScheduler } from '@kit.BackgroundTasksKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { RenewalProcessor } from '../domain/RenewalProcessor';
import { RenewalRuntime } from '../service/RenewalRuntime';

/** 系统触发时执行续费补偿。 */
export default class RenewalWorkAbility extends WorkSchedulerExtensionAbility {
  onWorkStart(work: workScheduler.WorkInfo): void {
    const context = this.context;
    const runtime = new RenewalRuntime(context);
    const processor = new RenewalProcessor(runtime, runtime);
    processor.run().then(() => {
      hilog.info(0, 'Subnook', '后台续费检查完成');
    }).catch(() => {
      hilog.error(0, 'Subnook', '后台续费检查失败');
    });
  }

  onWorkStop(work: workScheduler.WorkInfo): void {
    hilog.info(0, 'Subnook', '后台续费任务停止');
  }
}
