import { AppStore } from '../state/AppStore';

/**
 * 页面底层：深暗底 + 顶部紫蓝氛围光晕。
 * 极简模式（设置里可切换）→ 纯黑无光晕，用来对比滚动性能。
 */
@ComponentV2
export struct GlassBackdrop {
  @Param simple: boolean = false;
  /** 顶部安全区高度：光晕从状态栏下方开始，避免遮罩与渐变出现色差断层 */
  @Param topInset: number = 0;

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column().width('100%').height('100%')
        .backgroundColor(this.simple ? $r('app.color.simple_bg') : $r('app.color.bg_grad_top'))
      if (!this.simple) {
        // 顶部紫蓝光晕：中心 #3B2D7A(45%)，向下 45% 屏幕高度渐隐到透明
        Column()
          .width('100%').height('45%')
          .radialGradient({
            center: ['50%', '0%'],
            radius: 620,
            colors: [[$r('app.color.glow_top'), 0], [$r('app.color.glow_mid'), 0.45], [$r('app.color.glow_end'), 1]]
          })
      }
    }
    .width('100%').height('100%')
  }
}
